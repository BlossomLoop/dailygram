import 'dart:convert';

import 'package:dailygram/core/time/business_date.dart';

/// Builds the cross-platform stable identity for one reminder occurrence.
///
/// The `dg1` contract uses UTF-8 byte-length-prefixed components. This keeps
/// separators unambiguous without relying on platform-specific URL encoders.
String buildStableReminderId({
  required String ownerType,
  required String ownerId,
  required String sourceTimeId,
  required BusinessDate businessDate,
  required String kindCode,
  required int sequence,
}) {
  final values = <String>[
    _required(ownerType, 'ownerType'),
    _required(ownerId, 'ownerId'),
    _required(sourceTimeId, 'sourceTimeId'),
    businessDate.toString(),
    _required(kindCode, 'kindCode'),
    sequence.toString(),
  ];
  return 'dg1|${values.map(_lengthPrefix).join('|')}';
}

String _required(String value, String name) {
  final normalized = value.trim();
  if (normalized.isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be blank.');
  }
  return normalized;
}

String _lengthPrefix(String value) => '${utf8.encode(value).length}:$value';
