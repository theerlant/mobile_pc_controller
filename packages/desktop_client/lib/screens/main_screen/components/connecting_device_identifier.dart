import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:ui/ui.dart';

class ConnectingDeviceIdentifier extends StatelessWidget {
  final String deviceName;
  final String ipAddress;
  final double? width;
  final double? height;

  const new(
    this.deviceName,
    this.ipAddress, {
    super.key,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      width: width,
      height: height,
      variant: AppCardVariant.darker,
      padding: AppSpacings.edgeInsetsLarge,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacings.paddingMedium,
        children: [
          Icon(PhosphorIconsRegular.deviceMobile, size: 32.0),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacings.paddingMedium,
            children: [
              BodyText(deviceName),
              LabelText.item(ipAddress),
            ],
          ),
        ],
      ),
    );
  }
}
