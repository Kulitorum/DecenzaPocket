// iOS: the store, widget state and ready estimate are Swift (ios/Shared, ios/PocketBridge.swift),
// shared with the widget. This file only crosses from C++ into PocketBridge.
#include "nativebridge.h"

#include <QJsonDocument>
#include <QJsonObject>

#import <Foundation/Foundation.h>

@interface PocketBridge : NSObject
+ (nullable NSString*)credentialsJSON;
+ (void)saveCredentialsJSON:(NSString*)json;
+ (void)publishWidgetState:(NSString*)state;
+ (void)scheduleReadyEstimate:(NSInteger)averageWarmupSec;
+ (void)cancelReadyEstimate;
+ (void)recordWarmup:(NSInteger)seconds;
+ (void)requestNotificationPermission;
@end

namespace NativeBridge {
namespace {

// Looked up by name: the class is Swift, so there is no Objective-C symbol to link against.
Class bridge()
{
    return NSClassFromString(@"PocketBridge");
}

}  // namespace

PocketCredentials loadCredentials()
{
    const QJsonObject json = QJsonDocument::fromJson(
        QString::fromNSString([bridge() credentialsJSON] ?: @"{}").toUtf8()).object();
    return {json.value(QStringLiteral("safeUrl")).toString(), json.value(QStringLiteral("admission")).toString(),
            json.value(QStringLiteral("session")).toString()};
}

void saveCredentials(const PocketCredentials& credentials)
{
    const QJsonObject json{{QStringLiteral("safeUrl"), credentials.safeUrl},
                           {QStringLiteral("admission"), credentials.admission},
                           {QStringLiteral("session"), credentials.session}};
    [bridge() saveCredentialsJSON:QString::fromUtf8(QJsonDocument(json).toJson(QJsonDocument::Compact)).toNSString()];
    if (credentials.safeUrl.isEmpty())
        publishWidgetState(QString());
}

void publishWidgetState(const QString& state)
{
    [bridge() publishWidgetState:state.toNSString()];
}

// An estimate, not an alert on Ready: the app still plays its sound when it sees Ready.
bool startReadyAlert(std::optional<int> averageWarmupSec)
{
    [bridge() scheduleReadyEstimate:averageWarmupSec.value_or(0)];
    return false;
}

bool alertsOnReady() { return false; }

void cancelReadyAlert()
{
    [bridge() cancelReadyEstimate];
}

void recordWarmup(int seconds)
{
    [bridge() recordWarmup:seconds];
}

void requestNotificationPermission()
{
    [bridge() requestNotificationPermission];
}

}
