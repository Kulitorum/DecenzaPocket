#include "pairing/qrscanner.h"

#include <QCoreApplication>
#include <QImage>
#include <QMetaObject>
#include <QThreadPool>
#include <QVideoFrame>

#include <ReadBarcode.h>  // zxing-cpp built from source exports core/src, unprefixed

void QrScanner::setVideoSink(QVideoSink* sink)
{
    if (m_sink == sink)
        return;
    if (m_sink)
        disconnect(m_sink, nullptr, this, nullptr);
    m_sink = sink;
    if (m_sink)
        connect(m_sink, &QVideoSink::videoFrameChanged, this, &QrScanner::onFrame);
    emit videoSinkChanged();
}

void QrScanner::onFrame(const QVideoFrame& frame)
{
    if (m_decoding || !frame.isValid())
        return;
    m_decoding = true;
    QPointer<QrScanner> self(this);
    QThreadPool::globalInstance()->start([self, frame] {
        const QImage image = frame.toImage().convertToFormat(QImage::Format_Grayscale8);
        QString text;
        if (!image.isNull()) {
            const ZXing::ImageView view(image.constBits(), image.width(), image.height(),
                                        ZXing::ImageFormat::Lum, int(image.bytesPerLine()));
            const auto barcode = ZXing::ReadBarcode(
                view, ZXing::ReaderOptions().setFormats(ZXing::BarcodeFormat::QRCode));
            if (barcode.isValid())
                text = QString::fromStdString(barcode.text());
        }
        QMetaObject::invokeMethod(qApp, [self, text] {
            if (!self)
                return;
            self->m_decoding = false;
            if (!text.isEmpty())
                emit self->decoded(text);
        }, Qt::QueuedConnection);
    });
}
