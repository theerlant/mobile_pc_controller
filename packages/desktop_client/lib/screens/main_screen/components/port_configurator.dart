import 'package:desktop_client/main.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class PortConfigurator extends StatefulWidget {
  const new({super.key, this.provider});

  final AppRootProvider? provider;

  @override
  State<PortConfigurator> createState() => _PortConfiguratorState();
}

class _PortConfiguratorState extends State<PortConfigurator> {
  @override
  Widget build(BuildContext context) {
    final provider = widget.provider ?? AppRootProvider.of(context);

    if (provider == null) {
      return SizedBox.shrink(child: Text("Provider not found"));
    }

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          child: const LabelText.section("PORT"),
        ),
        Center(
          child: BodyText.display(provider.client.port.toString()),
        ),
      ],
    );
  }
}
