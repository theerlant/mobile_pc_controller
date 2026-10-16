import 'dart:io';

import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

/// Inner List
class NetworkInterfaceList extends StatefulWidget {
  const new({super.key, required this.interfaces});

  final List<NetworkInterface> interfaces;

  @override
  State<NetworkInterfaceList> createState() => _NetworkInterfaceListState();
}

class _NetworkInterfaceListState extends State<NetworkInterfaceList> {
  final ScrollController _controller = ScrollController();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacings.paddingMedium,
      children: [
        const LabelText.section("CONNECTED NETWORKS"),
        Expanded(
          child: Container(
            decoration: AppBorders.cardSurfaceDarker,
            child: ClipRRect(
              borderRadius: AppBorders.radiusLarge,
              child: Scrollbar(
                controller: _controller,
                thumbVisibility: true,
                trackVisibility: true,
                thickness: 6.0,
                child: ListView.builder(
                  controller: _controller,
                  itemCount: widget.interfaces.length,
                  itemBuilder: (context, index) {
                    final interface = widget.interfaces[index];

                    String? address;

                    for (var addr in interface.addresses) {
                      if (addr.type == InternetAddressType.IPv4) {
                        address = addr.address;
                        break;
                      }
                    }

                    if (address == null) {
                      return SizedBox.shrink();
                    }
                    return NetworkInterfaceEntry(
                      interfaceName: interface.name,
                      ipAddress: address,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Single Entry
class NetworkInterfaceEntry extends StatefulWidget {
  final String interfaceName;
  final String ipAddress;

  const NetworkInterfaceEntry({
    super.key,
    required this.interfaceName,
    required this.ipAddress,
  });

  @override
  State<NetworkInterfaceEntry> createState() => _NetworkInterfaceEntryState();
}

class _NetworkInterfaceEntryState extends State<NetworkInterfaceEntry> {
  final _isActive = ValueNotifier<bool>(false);

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _isActive.value = true,
      onExit: (_) => _isActive.value = false,
      child: Container(
        // Container wrapper because AnimatedContainer weird
        color: AppColors.background,
        child: ValueListenableBuilder(
          valueListenable: _isActive,
          builder: (context, isActive, child) {
            return AnimatedContainer(
              duration: Durations.short2,
              color: isActive ? AppColors.hover : Colors.transparent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: AppSpacings.edgeInsetsRegular,
                    child: Column(
                      spacing: AppSpacings.gapSmall,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LabelText.item(widget.interfaceName.toUpperCase()),
                        BodyText(widget.ipAddress),
                      ],
                    ),
                  ),
                  AppDividers.entry,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
