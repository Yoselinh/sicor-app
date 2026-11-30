const { setGlobalOptions } = require("firebase-functions");
const logger = require("firebase-functions/logger");

setGlobalOptions({ maxInstances: 10 });

// Cloud Functions reservadas para futuras funcionalidades.
// La IA de inventario usa google_generative_ai directamente desde Flutter
// con la API key inyectada vía --dart-define en tiempo de compilación.
