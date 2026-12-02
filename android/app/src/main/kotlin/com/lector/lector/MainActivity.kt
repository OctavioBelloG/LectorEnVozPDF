package com.lector.lector

import com.ryanheise.audioservice.AudioServiceActivity

// AudioServiceActivity comparte el FlutterEngine con el servicio de audio,
// necesario para que la lectura TTS continúe en segundo plano.
class MainActivity : AudioServiceActivity()
