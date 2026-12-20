/// URL de l'API. Par défaut 10.0.2.2 = machine hôte vue depuis l'émulateur Android.
/// Téléphone réel : `--dart-define=API_BASE_URL=http://<ip-du-pc>:3000`, ou réglage « Serveur » dans l'app.
const kDefaultApiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:3000');
