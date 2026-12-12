/// Layanan email OTP: SMTP asli di platform native, relay HTTP di web.
library;

import 'otp_mailer_base.dart';
import 'otp_mailer_io.dart' if (dart.library.html) 'otp_mailer_web.dart' as impl;

export 'otp_mailer_base.dart';

OtpMailer createOtpMailer() => impl.createPlatformOtpMailer();
