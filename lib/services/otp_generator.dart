import 'dart:math';

/// Membuat kode OTP 6 digit acak (client-side, sesuai desain "flawed OTP" proyek).
String generateOtpCode([Random? random]) {
  final Random rng = random ?? Random.secure();
  final int value = rng.nextInt(1000000);
  return value.toString().padLeft(6, '0');
}
