class StudyFile {
  const StudyFile({
    required this.id,
    required this.originalFilename,
    required this.sizeBytes,
    required this.visibility,
    required this.validationStatus,
    required this.moderationStatus,
    this.detectedMimeType,
    this.fileFormat,
    this.sha256Hash,
  });

  final String id;
  final String originalFilename;
  final int sizeBytes;
  final String visibility;
  final String validationStatus;
  final String moderationStatus;
  final String? detectedMimeType;
  final String? fileFormat;
  final String? sha256Hash;

  factory StudyFile.fromJson(Map<String, dynamic> json) => StudyFile(
    id: json['id'] as String,
    originalFilename: json['original_filename'] as String? ?? '',
    sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
    visibility: json['visibility'] as String? ?? 'private',
    validationStatus: json['validation_status'] as String? ?? 'pending',
    moderationStatus: json['moderation_status'] as String? ?? 'pending',
    detectedMimeType: json['detected_mime_type'] as String?,
    fileFormat: json['file_format'] as String?,
    sha256Hash: json['sha256_hash'] as String?,
  );
}

class StudyResource {
  const StudyResource({
    required this.id,
    required this.title,
    required this.description,
    required this.language,
    required this.resourceType,
    required this.downloadCount,
    this.academicYear,
    this.fileFormat,
    this.countryId,
    this.educationLevelId,
    this.institutionId,
    this.programmeId,
    this.courseId,
    this.subjectId,
    this.topicId,
    this.licenceId,
    this.licenceName,
    this.files = const [],
  });

  final String id;
  final String title;
  final String description;
  final String language;
  final String resourceType;
  final int downloadCount;
  final String? academicYear;
  final String? fileFormat;
  final String? countryId;
  final String? educationLevelId;
  final String? institutionId;
  final String? programmeId;
  final String? courseId;
  final String? subjectId;
  final String? topicId;
  final String? licenceId;
  final String? licenceName;
  final List<StudyFile> files;

  factory StudyResource.fromIndexJson(Map<String, dynamic> json) =>
      StudyResource(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        language: json['language'] as String? ?? 'en',
        resourceType: json['resource_type'] as String? ?? 'document',
        downloadCount: (json['download_count'] as num?)?.toInt() ?? 0,
        academicYear: json['academic_year'] as String?,
        fileFormat: json['file_format'] as String?,
        countryId: json['country_id'] as String?,
        educationLevelId: json['education_level_id'] as String?,
        institutionId: json['institution_id'] as String?,
        programmeId: json['programme_id'] as String?,
        courseId: json['course_id'] as String?,
        subjectId: json['subject_id'] as String?,
        topicId: json['topic_id'] as String?,
        licenceId: json['licence_id'] as String?,
      );

  factory StudyResource.fromDetailJson(Map<String, dynamic> json) {
    final versions = _asMapList(json['resource_versions']);
    final files = versions
        .expand((version) => _asMapList(version['resource_files']))
        .map(StudyFile.fromJson)
        .toList(growable: false);
    final licence = json['licences'];

    return StudyResource(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      language: json['language'] as String? ?? 'en',
      resourceType: json['resource_type'] as String? ?? 'document',
      downloadCount: (json['download_count'] as num?)?.toInt() ?? 0,
      academicYear: json['academic_year'] as String?,
      fileFormat: json['file_format'] as String?,
      countryId: json['country_id'] as String?,
      educationLevelId: json['education_level_id'] as String?,
      institutionId: json['institution_id'] as String?,
      programmeId: json['programme_id'] as String?,
      courseId: json['course_id'] as String?,
      subjectId: json['subject_id'] as String?,
      topicId: json['topic_id'] as String?,
      licenceId: json['licence_id'] as String?,
      licenceName: licence is Map<String, dynamic>
          ? licence['name'] as String?
          : null,
      files: files,
    );
  }
}

List<Map<String, dynamic>> _asMapList(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map<String, dynamic>>().toList(growable: false);
}
