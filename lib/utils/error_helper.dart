String friendlyErrorMessage(Object error) {
  if (error is FormatException) {
    return error.message;
  }
  var message = error.toString().trim();
  const prefixes = [
    'Bad state: ',
    'FormatException: ',
    'StateError: ',
    'Invalid argument(s): ',
    'Exception: ',
  ];
  for (final prefix in prefixes) {
    if (message.startsWith(prefix)) {
      message = message.substring(prefix.length).trim();
    }
  }
  if (message.isEmpty) {
    return 'Terjadi kesalahan. Silakan coba lagi.';
  }
  return message;
}
