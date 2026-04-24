import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../services/app_settings_service.dart';
import '../services/auth_service.dart';
import '../services/report_service.dart';
import '../utils/app_strings.dart';
import '../utils/theme.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? mapController;
  final Set<Marker> markers = {};
  LatLng? currentLocation;
  bool _isLoading = true;
  String? _errorMessage;

  static const LatLng _rwandaCenter = LatLng(-1.9536, 29.8739);

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  Future<void> _initializeMap() async {
    try {
      // Request location permission
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }

      final position = await Geolocator.getCurrentPosition(
        timeLimit: const Duration(seconds: 10),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw TimeoutException('Location request timed out'),
      );

      if (mounted) {
        setState(() {
          currentLocation = LatLng(position.latitude, position.longitude);
        });
        await _loadReportMarkers();
        setState(() => _isLoading = false);
      }
    } on TimeoutException {
      // Use default location on timeout
      if (mounted) {
        debugPrint('Location timeout, using Rwanda default');
        setState(() {
          currentLocation = _rwandaCenter;
          _isLoading = false;
        });
        await _loadReportMarkers();
      }
    } catch (e) {
      debugPrint('Error initializing map: $e');
      if (mounted) {
        setState(() {
          currentLocation = _rwandaCenter;
          _errorMessage = 'Could not get location. Using default location.';
          _isLoading = false;
        });
        await _loadReportMarkers();
      }
    }
  }

  Future<void> _loadReportMarkers() async {
    try {
      final user = context.read<AuthService>().currentUser;
      if (user == null) return;

      final reportService = context.read<ReportService>();

      final reports = await reportService.getLeaderReports(
        role: user.role,
        village: user.village ?? '',
        cell: user.cell ?? '',
        sector: user.sector ?? '',
        district: user.district ?? '',
      ).first;

      final newMarkers = <Marker>{};
      for (final report in reports) {
        try {
          final lat = report.location['latitude'];
          final lng = report.location['longitude'];

          if (lat != null && lng != null) {
            final hue = _getMarkerHue(report.status);

            newMarkers.add(
              Marker(
                markerId: MarkerId(report.reportId),
                position: LatLng(lat as double, lng as double),
                infoWindow: InfoWindow(
                  title: report.title.isNotEmpty ? report.title : report.category,
                  snippet: '${report.status} • ${report.location['village'] ?? 'Unknown'}',
                ),
                icon: BitmapDescriptor.defaultMarkerWithHue(hue),
              ),
            );
          }
        } catch (e) {
          debugPrint('Error creating marker for report ${report.reportId}: $e');
        }
      }

      if (mounted) {
        setState(() {
          markers.clear();
          markers.addAll(newMarkers);
        });
      }
    } catch (e) {
      debugPrint('Error loading report markers: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Error loading reports on map';
        });
      }
    }
  }

  double _getMarkerHue(String status) {
    switch (status) {
      case 'pending':
        return BitmapDescriptor.hueYellow;
      case 'in-progress':
        return BitmapDescriptor.hueBlue;
      case 'resolved':
        return BitmapDescriptor.hueGreen;
      case 'escalated':
        return BitmapDescriptor.hueOrange;
      case 'rejected':
        return BitmapDescriptor.hueRed;
      default:
        return BitmapDescriptor.hueRed;
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    if (mounted) {
      mapController = controller;
      if (currentLocation != null) {
        mapController?.animateCamera(
          CameraUpdate.newLatLng(currentLocation!),
        );
      }
    }
  }

  Future<void> _centerOnCurrentLocation() async {
    if (mapController == null || currentLocation == null) return;
    await mapController!.animateCamera(
      CameraUpdate.newLatLng(currentLocation!),
    );
  }

  @override
  void dispose() {
    mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppSettingsService>().language;
    String t(String key) => AppStrings.tr(language, key);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(t('map')),
        actions: [
          if (currentLocation != null && mapController != null)
            IconButton(
              icon: const Icon(Icons.location_on),
              tooltip: 'Center on current location',
              onPressed: _centerOnCurrentLocation,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : currentLocation == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.location_off, size: 48, color: AppColors.textMuted),
                      const SizedBox(height: 16),
                      Text(
                        'Unable to load map',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          _errorMessage ?? 'Please enable location services',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () {
                          setState(() => _isLoading = true);
                          _initializeMap();
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _buildMapView(context),
    );
  }

  Widget _buildMapView(BuildContext context) {
    return Stack(
      children: [
        GoogleMap(
          onMapCreated: _onMapCreated,
          initialCameraPosition: CameraPosition(
            target: currentLocation!,
            zoom: 11,
          ),
          markers: markers,
          myLocationEnabled: true,
          myLocationButtonEnabled: false,
          compassEnabled: true,
          mapToolbarEnabled: true,
          zoomControlsEnabled: true,
        ),
        // Legend
        Positioned(
          bottom: 20,
          right: 16,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Report Status',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const _LegendItem('Pending', AppColors.warning),
                const _LegendItem('In Progress', Colors.blue),
                const _LegendItem('Resolved', AppColors.success),
                const _LegendItem('Escalated', Colors.orange),
                const _LegendItem('Rejected', Colors.red),
                const SizedBox(height: 8),
                Text(
                  'Total: ${markers.length} reports',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Error banner
        if (_errorMessage != null)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendItem(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
