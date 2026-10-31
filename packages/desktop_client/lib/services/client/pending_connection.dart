import 'dart:io';

/// An inbound `ConnectRequestPacket` waiting for the desktop's verdict.
///
/// The request carries [compareCode], the decoded 6-digit code to display for
/// one-tap numeric comparison ("phone shows X — does yours show X?"). `null`
/// means a legacy request with no code material: fall back to manual typing
/// via `Client.verifyCode`.
///
/// Either path proves knowledge by sending `SHA256(code || requestId)`; the
/// mobile checks it and answers with a `ConnectFinalPacket`.
final class PendingConnection {
  const PendingConnection({
    required this.requestId,
    required this.sessionToken,
    required this.mobileDeviceId,
    required this.mobileDeviceName,
    required this.address,
    required this.port,
    this.compareCode,
    this.verifySent = false,
  });

  final int requestId;

  /// Token both sides adopt if the handshake completes.
  final int sessionToken;

  final int mobileDeviceId;
  final String mobileDeviceName;
  final InternetAddress address;
  final int port;

  /// Code shown on both screens, `null` for legacy senders.
  final String? compareCode;

  /// Whether a code proof was already submitted for this request.
  ///
  /// A later deny then also tears down a possibly half-established mobile
  /// side; without a prior verify the deny alone is unambiguous.
  final bool verifySent;

  PendingConnection copyWith({bool? verifySent}) {
    return PendingConnection(
      requestId: requestId,
      sessionToken: sessionToken,
      mobileDeviceId: mobileDeviceId,
      mobileDeviceName: mobileDeviceName,
      address: address,
      port: port,
      compareCode: compareCode,
      verifySent: verifySent ?? this.verifySent,
    );
  }
}
