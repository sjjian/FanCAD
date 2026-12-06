// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'command_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$CommandResultToJson(
  CommandResult instance,
) => <String, dynamic>{
  'status': _statusName(instance.status),
  if (_omitEmptyString(instance.message) case final value?) 'message': value,
  if (instance.data case final value?) 'data': value,
  if (_transactionChange(instance.transaction) case final value?)
    'change': value,
};
