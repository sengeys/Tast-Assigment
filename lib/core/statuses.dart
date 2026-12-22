const monkStatuses = <String>[
  'នៅវត្ត',
  'មិននៅវត្ត',
  'ទៅស្រុក',
  'លាចាកសិក្ខាបទ',
  'បានចេញពីវត្តហើយ',
];

const leaderStatuses = <String>[
  'អាចធ្វើបាន',
  'មិនអាចធ្វើបាន',
  'ឈប់ធ្វើអាចារ្យ',
  'ធ្វើអាចារ្យធម្មតា',
];

bool isFormerMonkStatus(Object? status) {
  final normalizedStatus = (status ?? '').toString().trim();
  return normalizedStatus == 'លាចាកសិក្ខាបទ' ||
      normalizedStatus == 'បានចេញពីវត្តហើយ' ||
      normalizedStatus == 'បានចាកចេញពីវត្ត';
}

bool shouldIncludeMonkInStats({
  required Object? status,
  required int attendanceCount,
}) =>
    !isFormerMonkStatus(status) || attendanceCount > 0;

bool canAttendWithMonks(Object? status) =>
    (status ?? monkStatuses.first) == monkStatuses.first;

bool canAttendAsLeader(Object? status) {
  final value = (status ?? leaderStatuses.first).toString();
  return value == leaderStatuses.first || value == leaderStatuses.last;
}
