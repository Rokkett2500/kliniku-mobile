import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;

import '../config.dart';
import 'otp_mailer_base.dart';

OtpMailer createPlatformOtpMailer() => WebOtpMailer();

/// Browser tidak dapat membuka koneksi SMTP langsung.
/// Jika EMAIL_RELAY_URL dikonfigurasi, email dikirim lewat relay HTTP
/// (lihat tool/mail_relay.dart). Jika tidak, aplikasi membuka jendela
/// tulis email (mailto) dengan kode OTP yang sudah terisi.
class WebOtpMailer implements OtpMailer {
  @override
  Future<void> sendOtp(OtpMail mail) async {
    final String relayUrl = AppConfig.emailRelayUrl;
    if (relayUrl.isNotEmpty) {
      await _sendViaRelay(relayUrl, mail.to, mail.subject, mail.body, isHtml: false);
      return;
    }
    _openMailComposer(mail.to, mail.subject, mail.body);
  }

  @override
  Future<void> sendEmail(EmailMessage message) async {
    final String relayUrl = AppConfig.emailRelayUrl;
    if (relayUrl.isNotEmpty) {
      await _sendViaRelay(relayUrl, message.to, message.subject, message.body, isHtml: message.isHtml);
      return;
    }

    // Tanpa relay, buka klien email dengan versi teks dari isi email.
    _openMailComposer(
      message.to,
      message.subject,
      message.isHtml ? _htmlToPlainText(message.body) : message.body,
    );
  }

  Future<void> _sendViaRelay(
    String relayUrl,
    String to,
    String subject,
    String body, {
    required bool isHtml,
  }) async {
    final Completer<void> completer = Completer<void>();
    final html.HttpRequest request = html.HttpRequest();

    request.open('POST', relayUrl);
    request.setRequestHeader('Content-Type', 'application/json');
    request.onLoad.listen((_) {
      final int status = request.status ?? 0;
      if (status >= 200 && status < 300) {
        if (!completer.isCompleted) completer.complete();
      } else if (!completer.isCompleted) {
        completer.completeError(
          OtpMailException('Relay email menolak permintaan ($status): ${request.responseText ?? ''}'),
        );
      }
    });
    request.onError.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(const OtpMailException('Relay email tidak dapat dihubungi.'));
      }
    });
    request.send(jsonEncode(<String, dynamic>{
      'to': to,
      'subject': subject,
      if (isHtml) 'html': body else 'text': body,
    }));

    await completer.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () => throw const OtpMailException('Relay email tidak merespons (timeout).'),
    );
  }

  void _openMailComposer(String to, String subject, String body) {
    final String href = 'mailto:$to'
        '?subject=${Uri.encodeComponent(subject)}'
        '&body=${Uri.encodeComponent(body)}';
    final html.AnchorElement anchor = html.AnchorElement(href: href);
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
  }

  /// Konversi HTML email menjadi teks sederhana untuk fallback mailto.
  String _htmlToPlainText(String rawHtml) {
    return rawHtml
        .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|tr|h[1-6]|li)>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll(RegExp(r'&#39;|&apos;'), "'")
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n\s*\n+'), '\n\n')
        .trim();
  }
}
