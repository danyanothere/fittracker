// Registration checks: email syntax, "does this domain accept mail", password rules.

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

final _emailShape = RegExp(
    r"^[a-z0-9!#$%&'*+/=?^_`{|}~-]+(\.[a-z0-9!#$%&'*+/=?^_`{|}~-]+)*"
    r'@([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]*[a-z0-9]$');

String normalizeEmail(String email) => email.trim().toLowerCase();

bool isEmailShape(String email) =>
    email.length <= 254 &&
    email.indexOf('@') <= 64 &&
    _emailShape.hasMatch(email);

const _common = {
  'password1', 'qwerty123', 'qwerty12', 'qwerty1234', '1q2w3e4r', '1q2w3e4r5t',
  'abc12345', 'abcd1234', 'a1234567', 'admin123', 'pass1234', 'password123',
  'iloveyou1', 'zaq12wsx', '1qaz2wsx',
};

/// Null when the password is acceptable, otherwise the reason.
String? passwordProblem(String password, String email) {
  if (password.length < 8) return 'At least 8 characters are required';
  if (password.length > 128) return 'At most 128 characters are allowed';
  if (!password.contains(RegExp(r'\p{L}', unicode: true)) ||
      !password.contains(RegExp(r'\d'))) {
    return 'A letter and a digit are required';
  }
  final lower = password.toLowerCase();
  if (_common.contains(lower) || lower == email || lower == email.split('@').first) {
    return 'The password is too easy to guess';
  }
  return null;
}

/// False only when DNS clearly says the domain cannot receive mail.
/// Without DNS access the answer is true, so registration never depends on it.
Future<bool> domainAcceptsMail(String domain) async {
  final mx = await _query(domain, _typeMx);
  if (mx == null) return true;
  if (mx.rcode == 3) return false; // no such domain
  if (mx.rcode != 0) return true;
  if (mx.nullMx) return false; // RFC 7505: "this domain takes no mail"
  if (mx.records > 0) return true;
  // RFC 5321: without MX, mail goes to the address record
  final a = await _query(domain, _typeA);
  if (a == null || a.rcode != 0 || a.records > 0) return true;
  final aaaa = await _query(domain, _typeAaaa);
  return aaaa == null || aaaa.rcode != 0 || aaaa.records > 0;
}

const _typeA = 1, _typeMx = 15, _typeAaaa = 28;

typedef DnsAnswer = ({int rcode, int records, bool nullMx});

Future<DnsAnswer?> _query(String domain, int type) async {
  for (final server in const ['1.1.1.1', '8.8.8.8']) {
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final id = Random.secure().nextInt(65536);
      final reply = Completer<DnsAnswer>();
      socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final data = socket?.receive()?.data;
        if (data == null || reply.isCompleted) return;
        final answer = parseDns(data, id, type);
        if (answer != null) reply.complete(answer);
      }, onError: (_) {});
      socket.send(buildDns(domain, id, type), InternetAddress(server), 53);
      return await reply.future.timeout(const Duration(milliseconds: 1200));
    } on TimeoutException {
      continue;
    } on SocketException {
      continue;
    } finally {
      socket?.close();
    }
  }
  return null;
}

Uint8List buildDns(String domain, int id, int type) {
  final out = BytesBuilder()
    ..add([id >> 8, id & 255, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0]); // recursion, 1 question
  for (final label in domain.split('.')) {
    out
      ..addByte(label.length)
      ..add(label.codeUnits);
  }
  out.add([0, 0, type, 0, 1]);
  return out.toBytes();
}

/// Null when the packet is broken or is not the answer to [id].
DnsAnswer? parseDns(Uint8List d, int id, int type) {
  try {
    int u16(int i) => d[i] << 8 | d[i + 1];
    int skipName(int i) {
      while (d[i] != 0) {
        if (d[i] >= 192) return i + 2; // compression pointer
        i += d[i] + 1;
      }
      return i + 1;
    }

    if (u16(0) != id || d[2] < 128) return null;
    var pos = 12;
    for (var q = u16(4); q > 0; q--) {
      pos = skipName(pos) + 4;
    }
    var records = 0;
    var nullMx = false;
    for (var a = u16(6); a > 0; a--) {
      pos = skipName(pos);
      final length = u16(pos + 8);
      if (u16(pos) == type) {
        records++;
        if (type == _typeMx && length == 3 && d[pos + 12] == 0) nullMx = true;
      }
      pos += 10 + length;
    }
    return (rcode: d[3] & 15, records: records, nullMx: nullMx);
  } on RangeError {
    return null;
  }
}
