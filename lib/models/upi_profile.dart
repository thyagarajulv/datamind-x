import 'package:clock/clock.dart';

/// Represents a saved merchant or personal UPI profile.
class UpiProfile {
  const UpiProfile({
    required this.id,
    required this.vpa,
    required this.displayName,
    required this.defaultDurationSeconds,
    required this.createdAt,
  });

  final String id;
  final String vpa;
  final String displayName;
  final int defaultDurationSeconds;
  final DateTime createdAt;

  Duration get defaultDuration => Duration(seconds: defaultDurationSeconds);

  UpiProfile copyWith({
    String? id,
    String? vpa,
    String? displayName,
    int? defaultDurationSeconds,
    DateTime? createdAt,
  }) {
    return UpiProfile(
      id: id ?? this.id,
      vpa: vpa ?? this.vpa,
      displayName: displayName ?? this.displayName,
      defaultDurationSeconds:
          defaultDurationSeconds ?? this.defaultDurationSeconds,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'vpa': vpa,
      'displayName': displayName,
      'defaultDurationSeconds': defaultDurationSeconds,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UpiProfile.fromJson(Map<String, dynamic> json) {
    return UpiProfile(
      id: json['id'] as String,
      vpa: json['vpa'] as String,
      displayName: json['displayName'] as String,
      defaultDurationSeconds: (json['defaultDurationSeconds'] as num?)?.toInt() ?? 120,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          clock.now(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UpiProfile &&
        other.id == id &&
        other.vpa == vpa &&
        other.displayName == displayName &&
        other.defaultDurationSeconds == defaultDurationSeconds &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        vpa,
        displayName,
        defaultDurationSeconds,
        createdAt,
      );
}
