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
      await _sendViaRelay(relayUrl, mail);
      return;
    }
    _openMailComposer(mail);
  }

  Future<void> _sendViaRelay(String relayUrl, OtpMail mail) async {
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
    request.send(jsonEncode(<String, String>{
      'to': mail.to,
      'subject': mail.subject,
      'text': mail.body,
    }));

    await completer.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () => throw const OtpMailException('Relay email tidak merespons (timeout).'),
    );
  }

  void _openMailComposer(OtpMail mail) {
    final String href = 'mailto:${mail.to}'
        '?subject=${Uri.encodeComponent(mail.subject)}'
        '&body=${Uri.encodeComponent(mail.body)}';
    final html.AnchorElement anchor = html.AnchorElement(href: href);
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
  }
}
