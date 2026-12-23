// Port of lookupGstin in lib/services.js. The server does the lookup; the app
// only keeps the result in the customer record.
import 'api.dart';
import 'gst.dart';

class GstLookupResult {
  const GstLookupResult({
    this.ok = false,
    this.connected = false,
    this.gstin = '',
    this.legalName = '',
    this.tradeName = '',
    this.address = '',
    this.stateCode = '',
    this.stateName = '',
    this.status = '',
    this.error = '',
  });

  /// False when the GSTIN itself is wrong or the lookup failed.
  final bool ok;

  /// False when the GSTIN is valid but live lookup is not available (503).
  final bool connected;
  final String gstin, legalName, tradeName, address, stateCode, stateName, status, error;
}

Future<GstLookupResult> lookupGstin(String raw, {String? token, bool online = true}) async {
  final check = checkGstin(raw);
  if (!check.ok) {
    return GstLookupResult(error: check.msg.isEmpty ? 'Enter the 15-character GSTIN' : check.msg);
  }
  try {
    final j = await gstLookup(check.gstin, token);
    String f(String key) => j[key] == null ? '' : '${j[key]}';
    final state = f('stateCode').isEmpty ? check.stateCode : f('stateCode');
    return GstLookupResult(
      ok: true,
      connected: true,
      gstin: check.gstin,
      legalName: f('legalName'),
      tradeName: f('tradeName'),
      address: f('address'),
      stateCode: state,
      stateName: kStates[state] ?? '',
      status: f('status'),
    );
  } on ApiError catch (e) {
    if (e.status == 503) {
      return GstLookupResult(
        ok: true,
        connected: false,
        gstin: check.gstin,
        stateCode: check.stateCode,
        stateName: kStates[check.stateCode] ?? '',
      );
    }
    if (e.status == 404) {
      return const GstLookupResult(error: 'No business found for this GSTIN. Check the number.');
    }
    return GstLookupResult(
      error: online ? 'The lookup did not answer. Enter the details by hand.' : 'No internet. Enter the details by hand.',
    );
  }
}
