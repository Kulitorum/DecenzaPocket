package io.github.kulitorum.decenzapocket;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.List;

// Decenza's Remote Web Access as the widget and its workers use it. The same rules as
// PocketClient in the app: GET /web/<token> admits (303 + __Host-decenza_remote), a request
// without a valid admission gets no answer, and a rotated token answers that GET with 404.
final class PocketApi {

    static final String PREFS = "pocket";
    private static final String ADMISSION_COOKIE = "__Host-decenza_remote";
    private static final String SESSION_COOKIE = "decenza_session";
    private static final int TIMEOUT_MS = 10000;

    enum Outcome { OK, SIGN_IN, RELINK, UNREACHABLE, UNPAIRED }

    static final class Result {
        final Outcome outcome;
        final JSONObject body;
        Result(Outcome outcome, JSONObject body) { this.outcome = outcome; this.body = body; }

        // The widget state this result shows, given the machine's awake state on success.
        String widgetState(boolean awake) {
            switch (outcome) {
                case OK: return awake ? "awake" : "asleep";
                case SIGN_IN: return "signin";
                case RELINK: return "relink";
                case UNPAIRED: return "";
                default: return "unreachable";
            }
        }
    }

    private PocketApi() {}

    static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    static String load(Context context, String key) {
        return prefs(context).getString(key, "");
    }

    static Result status(Context context) {
        return request(context, "GET", "/api/pocket/status");
    }

    static Result power(Context context, boolean wake) {
        return request(context, "POST", wake ? "/api/power/wake" : "/api/power/sleep");
    }

    private static Result request(Context context, String method, String path) {
        String safeUrl = load(context, "safe_url");
        if (safeUrl.isEmpty())
            return new Result(Outcome.UNPAIRED, null);
        String origin = safeUrl.substring(0, safeUrl.indexOf("/web/"));

        Response response = null;
        if (!load(context, "admission").isEmpty())
            response = send(context, method, origin + path);
        if (response == null || response.code == 0 || response.code >= 500) {
            Result refused = admit(context, safeUrl);
            if (refused != null)
                return refused;
            response = send(context, method, origin + path);
        }
        if (response.code == 401) {
            prefs(context).edit().putString("session", "").apply();
            return new Result(Outcome.SIGN_IN, null);
        }
        if (response.code / 100 != 2)
            return new Result(Outcome.UNREACHABLE, null);
        try {
            return new Result(Outcome.OK, new JSONObject(response.body.isEmpty() ? "{}" : response.body));
        } catch (Exception e) {
            return new Result(Outcome.OK, new JSONObject());
        }
    }

    // Null when admitted; otherwise why not.
    private static Result admit(Context context, String safeUrl) {
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) new URL(safeUrl).openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(TIMEOUT_MS);
            int code = conn.getResponseCode();
            if (code == 404)
                return new Result(Outcome.RELINK, null);
            String admission = code == 303 ? cookie(conn, ADMISSION_COOKIE) : "";
            if (admission.isEmpty())
                return new Result(Outcome.UNREACHABLE, null);
            prefs(context).edit().putString("admission", admission).apply();
            return null;
        } catch (Exception e) {
            return new Result(Outcome.UNREACHABLE, null);
        } finally {
            if (conn != null)
                conn.disconnect();
        }
    }

    private static final class Response {
        final int code;
        final String body;
        Response(int code, String body) { this.code = code; this.body = body; }
    }

    private static Response send(Context context, String method, String url) {
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) new URL(url).openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(TIMEOUT_MS);
            conn.setRequestMethod(method);
            String cookies = ADMISSION_COOKIE + "=" + load(context, "admission");
            String session = load(context, "session");
            if (!session.isEmpty())
                cookies += "; " + SESSION_COOKIE + "=" + session;
            conn.setRequestProperty("Cookie", cookies);
            if ("POST".equals(method)) {
                conn.setDoOutput(true);
                conn.setFixedLengthStreamingMode(0);
                conn.getOutputStream().close();
            }
            int code = conn.getResponseCode();
            InputStream in = code < 400 ? conn.getInputStream() : conn.getErrorStream();
            return new Response(code, in == null ? "" : read(in));
        } catch (Exception e) {
            return new Response(0, "");
        } finally {
            if (conn != null)
                conn.disconnect();
        }
    }

    private static String cookie(HttpURLConnection conn, String name) {
        List<String> headers = conn.getHeaderFields().get("Set-Cookie");
        if (headers == null)
            return "";
        for (String header : headers) {
            if (header.startsWith(name + "=")) {
                int end = header.indexOf(';');
                return header.substring(name.length() + 1, end < 0 ? header.length() : end);
            }
        }
        return "";
    }

    private static String read(InputStream in) throws Exception {
        try (InputStream stream = in) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[4096];
            int n;
            while ((n = stream.read(buffer)) != -1)
                out.write(buffer, 0, n);
            return out.toString("UTF-8");
        }
    }
}
