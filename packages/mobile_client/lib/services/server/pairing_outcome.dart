/// How a pairing attempt ended.
///
/// Set on the server when a request stops being in flight, so the UI can
/// tell "the desktop declined" from "the codes did not match" from "we ran
/// out of time" without having to correlate the individual callbacks.
enum PairingOutcome {
  /// No attempt has ended yet (a request is in flight, or none was made).
  none,

  /// The desktop accepted the compare code; the session is established.
  connected,

  /// The desktop rejected the request.
  denied,

  /// The desktop submitted a code that did not verify.
  verificationFailed,

  /// No answer arrived before `Server.ackTimeout`.
  timeout,

  /// The request was dropped before it was answered: the local side
  /// cancelled it, or the remote walked away.
  cancelled,
}
