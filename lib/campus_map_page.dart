
import 'package:flutter/material.dart';

import 'facility_booking_page.dart';
import 'ui_kit.dart';

class CampusMapPage extends StatefulWidget {
  final String adminRole;

  const CampusMapPage({
    super.key,
    required this.adminRole,
  });

  @override
  State<CampusMapPage> createState() => _CampusMapPageState();
}

class _CampusMapPageState extends State<CampusMapPage> {
  final TransformationController _transformationController =
  TransformationController();

  int selectedFloorIndex = 0;

  final List<Map<String, String>> floors = [
    {
      'building': 'BCAED',
      'floor': 'Second Floor',
      'image': 'assets/campus_map/bcaed_second_floor.png',
      'description': 'BCAED building floor layout.',
    },
    {
      'building': 'BSCS',
      'floor': 'Ground Floor',
      'image': 'assets/campus_map/bscs_ground_floor.png',
      'description': 'BSCS offices, laboratories, and facilities.',
    },
    {
      'building': 'BS Entrepreneurship',
      'floor': 'Basement',
      'image': 'assets/campus_map/entrep_basement.png',
      'description': 'Entrepreneurship classrooms and facilities.',
    },
    {
      'building': 'TM',
      'floor': 'First Floor',
      'image': 'assets/campus_map/tm_first_floor.png',
      'description': 'TM building floor layout.',
    },
  ];

  Map<String, String> get selectedFloor =>
      floors[selectedFloorIndex];

  void _selectFloor(int index) {
    setState(() {
      selectedFloorIndex = index;
      _transformationController.value = Matrix4.identity();
    });
  }

  void _zoomIn() {
    final current = _transformationController.value.clone();
    final scale = current.getMaxScaleOnAxis();

    if (scale < 4) {
      _transformationController.value =
      current..scaleByDouble(1.25, 1.25, 1.0, 1.0);
    }
  }

  void _zoomOut() {
    final current = _transformationController.value.clone();
    final scale = current.getMaxScaleOnAxis();

    if (scale > 0.7) {
      _transformationController.value =
      current..scaleByDouble(0.8, 0.8, 1.0, 1.0);
    }
  }

  void _resetZoom() {
    _transformationController.value = Matrix4.identity();
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  Widget _glassCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFE8C979).withValues(alpha: 0.85),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD6B65D).withValues(alpha: 0.13),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildFloorSelector() {
    return _glassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Select Building and Floor',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Choose a floor to view its campus layout.',
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: AppColors.sageBorder,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: selectedFloorIndex,
                isExpanded: true,
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.darkGreen,
                ),
                borderRadius: BorderRadius.circular(15),
                items: List.generate(floors.length, (index) {
                  final floor = floors[index];

                  return DropdownMenuItem<int>(
                    value: index,
                    child: Text(
                      '${floor['building']} - ${floor['floor']}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  );
                }),
                onChanged: (value) {
                  if (value != null) {
                    _selectFloor(value);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapViewer() {
    return _glassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 43,
                width: 43,
                decoration: BoxDecoration(
                  color: AppColors.mintSoft.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.map_rounded,
                  color: AppColors.darkGreen,
                  size: 23,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedFloor['building']!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      selectedFloor['floor']!,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mintSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'CAMPUS MAP',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkGreen,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            selectedFloor['description']!,
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 15),
          // MAP IMAGE - LANDSCAPE STYLE
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 340,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFE7EDE1),
                    Color(0xFFF3F0E4),
                    Color(0xFFE8EAD9),
                  ],
                ),
                border: Border.all(
                  color: const Color(0xFFE5CD8A),
                  width: 1.2,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: InteractiveViewer(
                      transformationController: _transformationController,
                      minScale: 0.7,
                      maxScale: 4,
                      boundaryMargin: const EdgeInsets.all(30),
                      child: Center(
                        child: Image.asset(
                          selectedFloor['image']!,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          errorBuilder: (context, error, stackTrace) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.broken_image_rounded,
                                      size: 45,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Unable to load campus map.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.darkGreen,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Please check the image filename and asset path.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  // ZOOM HINT
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.darkGreen.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.zoom_in_rounded,
                            color: Colors.white,
                            size: 13,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'PINCH TO ZOOM',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 13),

// ZOOM CONTROLS
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pinch or use the controls to zoom.',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              _zoomButton(
                icon: Icons.remove_rounded,
                onTap: _zoomOut,
              ),
              const SizedBox(width: 7),
              _zoomButton(
                icon: Icons.refresh_rounded,
                onTap: _resetZoom,
              ),
              const SizedBox(width: 7),
              _zoomButton(
                icon: Icons.add_rounded,
                onTap: _zoomIn,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _zoomButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          height: 37,
          width: 37,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: AppColors.sageBorder,
            ),
          ),
          child: Icon(
            icon,
            color: AppColors.darkGreen,
            size: 19,
          ),
        ),
      ),
    );
  }

  Widget _buildBookingShortcut() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FacilityBookingPage(
                adminRole: widget.adminRole,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFFFFF4D6),
                Color(0xFFF8F0D9),
                Color(0xFFEDF3E8),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFE5CD8A),
            ),
          ),
          child: Row(
            children: [
              Container(
                height: 45,
                width: 45,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.event_available_rounded,
                  color: AppColors.darkGreen,
                  size: 23,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FACILITY BOOKING',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Reserve a Room or Equipment',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.darkGreen,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor:
        AppColors.background.withValues(alpha: 0.95),
        foregroundColor: AppColors.darkGreen,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Campus Map',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.background,
              AppColors.paleSage.withValues(alpha: 0.35),
              AppColors.background,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // HEADER BANNER
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.darkGreen,
                        AppColors.forest,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(23),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.darkGreen
                            .withValues(alpha: 0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 48,
                        width: 48,
                        decoration: BoxDecoration(
                          color: Colors.white
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.white
                                .withValues(alpha: 0.2),
                          ),
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: Colors.white,
                          size: 25,
                        ),
                      ),
                      const SizedBox(height: 17),
                      const Text(
                        'Explore the Campus',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'View building layouts and floor maps to help locate school facilities and plan administrative tasks.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white
                              .withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.admin_panel_settings_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Admin Campus Guide',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // FLOOR SELECTOR
                _buildFloorSelector(),

                const SizedBox(height: 15),

                // MAP VIEWER
                _buildMapViewer(),

                const SizedBox(height: 15),

                // BOOKING SHORTCUT
                _buildBookingShortcut(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
