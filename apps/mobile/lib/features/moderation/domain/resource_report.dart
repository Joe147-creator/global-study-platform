enum ResourceReportReason {
  inaccurateInformation('inaccurate_information'),
  copyrightConcern('copyright_concern'),
  inappropriateContent('inappropriate_content'),
  privacyConcern('privacy_concern'),
  other('other');

  const ResourceReportReason(this.backendValue);

  final String backendValue;
}

enum ResourceReportSubmissionResult {
  submitted,
  queuedOffline,
  previewOnly,
  signInRequired,
}
