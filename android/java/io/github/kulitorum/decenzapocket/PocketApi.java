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
// A Decenza that does not admit /api/power/* remotely drops the request even right after a
// fresh admission: that Decenza needs an update.
final class PocketApi {

    static final String PREFS = "pocket";
    private static final String ADMISSION_COOKIE = "__Host-decenza_remote";
    private static final String SESSION_COOKIE = "decenza_session";
    private static final int TIMEOUT_MS = 10000;

    enum Outcome { OK, SIGN_IN, RELINK, UPDATE, UNREACHABLE, UNPAIRED }

    // The admission a Decenza without the power API dropped. Each admission is a 90-day
    // entry on Decenza, so the widget does not ask for another until the app has one.
    private static final String UPDATE_ADMISSION = "update_admission";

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
                case UPDATE: return "update";
                case UNPAIRED: return "";
                default: return "unreachable";
            }
        }
    }

    private PocketApi() {}

    // Decenza's MachineState phase (machinephase.h), so Ready here is Ready on the tablet.
    static boolean isReady(JSONObject status) {
        return "Ready".equals(status.optString("phase"));
    }

    static boolean isHeating(JSONObject status) {
        return "Heating".equals(status.optString("phase"));
    }

    // Asleep, Heating 85°C, Ready, or what the machine is doing.
    static String statusText(Context context, JSONObject status) {
        if (!status.optBoolean("connected", false))
            return context.getString(R.string.status_disconnected);
        if (!status.optBoolean("awake", false))
            return context.getString(R.string.status_asleep);
        String phase = status.optString("phase");
        switch (phase) {
            case "Ready": return context.getString(R.string.status_ready);
            case "Heating": {
                double temperature = status.optDouble("temperature", 0);
                return temperature > 0 ? context.getString(R.string.status_heating_temp, temperature)
                                       : context.getString(R.string.status_heating);
            }
            case "EspressoPreheating":
            case "Preinfusion":
            case "Pouring":
            case "Ending": return context.getString(R.string.status_brewing);
            case "Steaming":
            case "SteamPurge": return context.getString(R.string.status_steaming);
            case "HotWater": return context.getString(R.string.status_hot_water);
            case "Flushing": return context.getString(R.string.status_flushing);
            case "Refill": return context.getString(R.string.status_refill);
            case "Descaling": return context.getString(R.string.status_descaling);
            case "Cleaning": return context.getString(R.string.status_cleaning);
            default: return context.getString(R.string.status_idle);
        }
    }

    static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    static String load(Context context, String key) {
        return prefs(context).getString(key, "");
    }

    static void saveCredentials(Context context, String safeUrl, String admission, String session) {
        synchronized (PocketApi.class) {
            prefs(context).edit()
                    .putString("safe_url", safeUrl)
                    .putString("admission", admission)
                    .putString("session", session)
                    .apply();
        }
    }

    // Stores a request's result only while the link and the value it was sent with are still
    // the stored ones: Pocket may have unpaired, re-paired or signed in meanwhile.
    private static void replace(Context context, String safeUrl, String key, String sent, String value) {
        synchronized (PocketApi.class) {
            if (safeUrl.equals(load(context, "safe_url")) && sent.equals(load(context, key)))
                prefs(context).edit().putString(key, value).apply();
        }
    }

    static Result status(Context context) {
        return request(context, "GET", "/api/power/status");
    }

    static Result power(Context context, boolean wake) {
        return request(context, "POST", wake ? "/api/power/wake" : "/api/power/sleep");
    }

    private static Result request(Context context, String method, String path) {
        String safeUrl;
        String admission;
        String session;
        synchronized (PocketApi.class) {
            safeUrl = load(context, "safe_url");
            admission = load(context, "admission");
            session = load(context, "session");
        }
        if (safeUrl.isEmpty())
            return new Result(Outcome.UNPAIRED, null);
        String origin = safeUrl.substring(0, safeUrl.indexOf("/web/"));

        Response response = null;
        if (!admission.isEmpty())
            response = send(method, origin + path, admission, session);
        if (dropped(response)) {
            if (!admission.isEmpty() && admission.equals(load(context, UPDATE_ADMISSION)))
                return new Result(Outcome.UPDATE, null);
            Admission admitted = admit(safeUrl);
            if (admitted.refused != null)
                return new Result(admitted.refused, null);
            replace(context, safeUrl, "admission", admission, admitted.cookie);
            admission = admitted.cookie;
            response = send(method, origin + path, admission, session);
            if (dropped(response)) {
                prefs(context).edit().putString(UPDATE_ADMISSION, admission).apply();
                return new Result(Outcome.UPDATE, null);
            }
        }
        prefs(context).edit().remove(UPDATE_ADMISSION).apply();
        if (response.code == 401) {
            replace(context, safeUrl, "session", session, "");
            return new Result(Outcome.SIGN_IN, null);
        }
        if (response.code / 100 != 2)
            return new Result(Outcome.UNREACHABLE, null);
        try {
            return new Result(Outcome.OK, new JSONObject(response.body));
        } catch (Exception e) {
            return new Result(Outcome.UNREACHABLE, null);
        }
    }

    // No answer, or the Funnel's gateway error for none. Decenza's own 5xx is an answer.
    private static boolean dropped(Response response) {
        return response == null || response.code == 0 || response.code == 502 || response.code == 504;
    }

    // The admission cookie, or why there is none.
    private static final class Admission {
        final String cookie;
        final Outcome refused;
        Admission(String cookie, Outcome refused) { this.cookie = cookie; this.refused = refused; }
    }

    private static Admission admit(String safeUrl) {
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) new URL(safeUrl).openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(TIMEOUT_MS);
            int code = conn.getResponseCode();
            if (code == 404)
                return new Admission("", Outcome.RELINK);
            String admission = code == 303 ? cookie(conn, ADMISSION_COOKIE) : "";
            return new Admission(admission, admission.isEmpty() ? Outcome.UNREACHABLE : null);
        } catch (Exception e) {
            return new Admission("", Outcome.UNREACHABLE);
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

    private static Response send(String method, String url, String admission, String session) {
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) new URL(url).openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(TIMEOUT_MS);
            conn.setRequestMethod(method);
            String cookies = ADMISSION_COOKIE + "=" + admission;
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
