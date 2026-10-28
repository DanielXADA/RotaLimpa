import 'package:flutter/material.dart';
import '../services/truck_device_service.dart';

/// Nome físico apenas na apresentação; não muda a identidade histórica da escala.
class TruckIdentityText extends StatefulWidget {
  const TruckIdentityText({
    super.key,
    required this.fallback,
    this.prefix = 'Caminhão: ',
    this.style,
  });
  final String fallback, prefix;
  final TextStyle? style;
  @override
  State<TruckIdentityText> createState() => _TruckIdentityTextState();
}

class _TruckIdentityTextState extends State<TruckIdentityText> {
  late final Future<String?> name = load();
  Future<String?> load() async {
    try {
      return (await TruckDeviceService().current())?.name;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: name,
    builder: (context, snapshot) => Text(
      '${widget.prefix}${snapshot.data ?? widget.fallback}',
      style: widget.style,
    ),
  );
}
