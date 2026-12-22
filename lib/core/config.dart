// Default to the existing cloud service. Local development can still override
// the URL using --dart-define=API_URL=http://127.0.0.1:3000.
const configuredApi = String.fromEnvironment('API_URL');
const cloudApi = 'https://printlabs-backend.onrender.com';
final api = configuredApi.isNotEmpty ? configuredApi : cloudApi;
