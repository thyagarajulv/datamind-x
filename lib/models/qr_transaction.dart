import 'package:clock/clock.dart';

/// Lifecycle outcome for a generated time-bound QR request.
enum TransactionStatus {
  paid,
  expired;

  static TransactionStatus fromName(String? raw) {
    return raw == 'paid' ? TransactionStatus.paid : TransactionStatus.expired;
  }
}

/// Local audit log entry for a generated UPI QR payment request.
class QrTransaction {
  const QrTransaction({
    required this.id,
    required this.profileId,
    required this.profileName,
    required this.vpa,
    required this.amount,
    required this.note,
    required this.status,
    required this.durationSeconds,
    required this.createdAt,
    required this.completedAt,
  });

  final String id;
  final String profileId;
  final String profileName;
  final String vpa;
  final double amount;
  final String note;
  final TransactionStatus status;
  final int durationSeconds;
  final DateTime createdAt;
  final DateTime completedAt;

  QrTransaction copyWith({
    String? id,
    String? profileId,
    String? profileName,
    String? vpa,
    double? amount,
    String? note,
    TransactionStatus? status,
    int? durationSeconds,
    DateTime? createdAt,
    DateTime? completedAt,
  }) {
    return QrTransaction(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      profileName: profileName ?? this.profileName,
      vpa: vpa ?? this.vpa,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      status: status ?? this.status,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'profileId': profileId,
      'profileName': profileName,
      'vpa': vpa,
      'amount': amount,
      'note': note,
      'status': status.name,
      'durationSeconds': durationSeconds,
      'createdAt': createdAt.toIso8601String(),
      'completedAt': completedAt.toIso8601String(),
    };
  }

  factory QrTransaction.fromJson(Map<String, dynamic> json) {
    final now = clock.now();
    return QrTransaction(
      id: json['id'] as String,
      profileId: json['profileId'] as String? ?? '',
      profileName: json['profileName'] as String? ?? '',
      vpa: json['vpa'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      note: json['note'] as String? ?? '',
      status: TransactionStatus.fromName(json['status'] as String?),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 120,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      completedAt:
          DateTime.tryParse(json['completedAt'] as String? ?? '') ?? now,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is QrTransaction &&
        other.id == id &&
        other.profileId == profileId &&
        other.profileName == profileName &&
        other.vpa == vpa &&
        other.amount == amount &&
        other.note == note &&
        other.status == status &&
        other.durationSeconds == durationSeconds &&
        other.createdAt == createdAt &&
        other.completedAt == completedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        profileId,
        profileName,
        vpa,
        amount,
        note,
        status,
        durationSeconds,
        createdAt,
        completedAt,
      );
}
