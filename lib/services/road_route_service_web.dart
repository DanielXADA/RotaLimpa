import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/route_point_model.dart';

@JS('rotaLimpaCalcularRota')
external JSPromise<JSString>? _rotaLimpaCalcularRota(JSString pontosJson);

Future<List<LatLng>> calcularRotaPelasRuasPlatform(
  List<RoutePointModel> pontos,
) async {
  final pontosOriginais = pontos
      .map(
        (ponto) => LatLng(
          ponto.latitude,
          ponto.longitude,
        ),
      )
      .toList();

  if (pontos.length < 2) {
    return pontosOriginais;
  }

  try {
    if (!globalContext.hasProperty('rotaLimpaCalcularRota'.toJS).toDart) {
      return pontosOriginais;
    }

    final dados = pontos
        .map(
          (ponto) => {
            'latitude': ponto.latitude,
            'longitude': ponto.longitude,
          },
        )
        .toList();

    final pontosJson = jsonEncode(dados);
    final promise = _rotaLimpaCalcularRota(pontosJson.toJS);
    if (promise == null) return pontosOriginais;

    final jsResultado = await promise.toDart;
    final resposta = jsonDecode(jsResultado.toDart);

    if (resposta is! List) {
      return pontosOriginais;
    }

    return resposta.map<LatLng>((ponto) {
      final dadosPonto = Map<String, dynamic>.from(ponto as Map);
      return LatLng(
        (dadosPonto['latitude'] as num).toDouble(),
        (dadosPonto['longitude'] as num).toDouble(),
      );
    }).toList();
  } catch (_) {
    return pontosOriginais;
  }
}
