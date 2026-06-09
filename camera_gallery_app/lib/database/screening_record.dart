class ScreeningRecord {
  final int? id;
  final String patientName;
  final String patientId;
  final int? age;
  final String gender;
  final String diabetesType;
  final int? diabetesDurationYears;
  final String eyeSide;
  final String label;
  final double confidence;
  final String? predictedStageLabel;
  final String notes;
  final String source;
  final DateTime createdAt;

  const ScreeningRecord({
    this.id,
    required this.patientName,
    required this.patientId,
    required this.age,
    required this.gender,
    required this.diabetesType,
    required this.diabetesDurationYears,
    required this.eyeSide,
    required this.label,
    required this.confidence,
    required this.predictedStageLabel,
    required this.notes,
    required this.source,
    required this.createdAt,
  });

  ScreeningRecord copyWith({
    int? id,
    String? patientName,
    String? patientId,
    int? age,
    String? gender,
    String? diabetesType,
    int? diabetesDurationYears,
    String? eyeSide,
    String? label,
    double? confidence,
    String? predictedStageLabel,
    String? notes,
    String? source,
    DateTime? createdAt,
  }) {
    return ScreeningRecord(
      id: id ?? this.id,
      patientName: patientName ?? this.patientName,
      patientId: patientId ?? this.patientId,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      diabetesType: diabetesType ?? this.diabetesType,
      diabetesDurationYears:
          diabetesDurationYears ?? this.diabetesDurationYears,
      eyeSide: eyeSide ?? this.eyeSide,
      label: label ?? this.label,
      confidence: confidence ?? this.confidence,
      predictedStageLabel: predictedStageLabel ?? this.predictedStageLabel,
      notes: notes ?? this.notes,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'patientName': patientName,
      'patientId': patientId,
      'age': age,
      'gender': gender,
      'diabetesType': diabetesType,
      'diabetesDurationYears': diabetesDurationYears,
      'eyeSide': eyeSide,
      'label': label,
      'confidence': confidence,
      'predictedStageLabel': predictedStageLabel,
      'notes': notes,
      'source': source,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ScreeningRecord.fromMap(int id, Map<String, Object?> map) {
    return ScreeningRecord(
      id: id,
      patientName: (map['patientName'] ?? '').toString(),
      patientId: (map['patientId'] ?? '').toString(),
      age: map['age'] is int ? map['age'] as int : null,
      gender: (map['gender'] ?? '').toString(),
      diabetesType: (map['diabetesType'] ?? '').toString(),
      diabetesDurationYears: map['diabetesDurationYears'] is int
          ? map['diabetesDurationYears'] as int
          : null,
      eyeSide: (map['eyeSide'] ?? '').toString(),
      label: (map['label'] ?? '').toString(),
      confidence: (map['confidence'] is num)
          ? (map['confidence'] as num).toDouble()
          : 0,
      predictedStageLabel: map['predictedStageLabel']?.toString(),
      notes: (map['notes'] ?? '').toString(),
      source: (map['source'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((map['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}
