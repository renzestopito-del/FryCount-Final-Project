import 'package:flutter/material.dart';
import '../services/auth_service.dart';
const Color deepTeal = Color(0xFF03383D);
const Color mintGreen = Color(0xFF50F0CD);
const Color brightGreen = Color(0xFF00C995);
const Color creamWhite = Color(0xFFFFFEF4);

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const String pondImage = 'assets/images/pond_background.png';
  static const String fryImage = 'assets/images/milkfish_fry.png';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: deepTeal,
      body: LayoutBuilder(
        builder: (context, screen) {
          final mobile = screen.maxWidth < 800;

          return Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  pondImage,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: deepTeal),
                ),
              ),
              Positioned.fill(
                child: ColoredBox(
                  color: deepTeal.withValues(alpha: 0.20),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    const _Navbar(),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                mobile ? 22 : 65,
                                mobile ? 25 : 30,
                                mobile ? 22 : 65,
                                mobile ? 25 : 25,
                              ),
                              child: mobile
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const _HeroContent(mobile: true),
                                        const SizedBox(height: 28),
                                        const _FryPanel(height: 300),
                                      ],
                                    )
                                  : Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        const Expanded(
                                          flex: 11,
                                          child: _HeroContent(
                                            mobile: false,
                                          ),
                                        ),
                                        const SizedBox(width: 35),
                                        const Expanded(
                                          flex: 10,
                                          child: _FryPanel(height: 420),
                                        ),
                                      ],
                                    ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: mobile ? 22 : 70,
                              ),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final columns =
                                      constraints.maxWidth >= 850 ? 3 : 1;

                                  return GridView.count(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    crossAxisCount: columns,
                                    crossAxisSpacing: 30,
                                    mainAxisSpacing: 18,
                                    mainAxisExtent: 218,
                                    children: const [
                                      _FeatureCard(
                                        icon: Icons
                                            .add_photo_alternate_outlined,
                                        title: 'Upload an Image',
                                        description:
                                            'Select a milkfish fry photo\n'
                                            'for analysis.',
                                      ),
                                      _FeatureCard(
                                        icon: Icons.bolt_rounded,
                                        title: 'Instant Estimation',
                                        description:
                                            'View estimated count and\n'
                                            'density results.',
                                      ),
                                      _FeatureCard(
                                        icon: Icons.history_rounded,
                                        title: 'Analysis History',
                                        description:
                                            'Review previous image\n'
                                            'processing records.',
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ), // Padding

const SizedBox(height: 25),



// SAMPLE ANALYSIS PREVIEW
Padding(
  padding: const EdgeInsets.symmetric(horizontal: 24),
  child: Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: const Color(0xFF0B494C),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: const Color(0xFF00C99A).withValues(alpha: 0.4),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sample Analysis Preview',
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Example of FryCount AI-based milkfish fry detection.',
          style: TextStyle(color: Color(0xFF9BB9B8)),
        ),
        const SizedBox(height: 24),

        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 850;

            final imagePreview = ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                color: const Color(0xFF06383D),
                padding: const EdgeInsets.all(8),
                child: Image.asset(
                  'assets/images/sample_detection.png',
                  width: double.infinity,
                  height: isWide ? 420 : 280,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 220,
                      alignment: Alignment.center,
                      child: const Text(
                        'Sample detection image unavailable.',
                        style: TextStyle(color: Colors.white),
                      ),
                    );
                  },
                ),
              ),
            );

            final detectionDetails = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: Color(0xFF00C99A),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'AI Detection Visualization',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF06383D),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Detection Labels',
                        style: TextStyle(
                          color: Color(0xFF00C99A),
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Milkfish fry bounding boxes and confidence scores '
                        'are displayed in the sample image.',
                        style: TextStyle(
                          color: Colors.white,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'The highlighted boxes represent detected milkfish fry '
                  'in the example image.',
                  style: TextStyle(
                    color: Color(0xFF9BB9B8),
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Note: This is an example detection output, not a live analysis.',
                  style: TextStyle(
                    color: Color(0xFF9BB9B8),
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            );

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 6,
                    child: imagePreview,
                  ),
                  const SizedBox(width: 28),
                  Expanded(
                    flex: 4,
                    child: detectionDetails,
                  ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                imagePreview,
                const SizedBox(height: 20),
                const Divider(color: Color(0xFF39716F)),
                const SizedBox(height: 16),
                detectionDetails,
              ],
            );
          },
        ),
      ],
    ),
  ),
),

const SizedBox(height: 25),

const _WaveFooter(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Navbar extends StatelessWidget {
  const _Navbar();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 35,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xD9003037),
        border: Border(
          bottom: BorderSide(
            color: mintGreen.withValues(alpha: 0.8),
            width: 1,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 750;

          return Row(
            children: [
              const Icon(
                Icons.set_meal_rounded,
                color: mintGreen,
                size: 43,
              ),
              const SizedBox(width: 8),
              const Text(
                'Fry',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 29,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text(
                'Count',
                style: TextStyle(
                  color: mintGreen,
                  fontSize: 29,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              if (mobile)
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.menu,
                    color: Colors.white,
                  ),
                  onSelected: (value) {
                    if (value == '/login' ||
                        value == '/register') {
                      Navigator.pushNamed(context, value);
                    } else {
                      _showInfo(
  context,
  value == 'about'
      ? 'About FryCount'
      : 'How It Works',
  value == 'about'
      ? 'FryCount is a Milkfish Fry Counting and Density '
          'Estimation System that uses image processing '
          'technology to estimate the number and density '
          'of milkfish fry from uploaded images.\n\n'
          'Main Function:\n'
          '• Upload milkfish fry images.\n'
          '• Automatically detect and count fry.\n'
          '• Estimate fry density based on image analysis.\n\n'
          'Target Users:\n'
          '• Hatchery Operators\n'
          '• Fish Farmers\n'
          '• Aquaculture Practitioners.'
      : 'How to Use FryCount:\n\n'
          'STEP 1: Upload an Image\n'
          'Select a clear image containing milkfish fry '
          'from your device.\n\n'
          'STEP 2: AI Image Analysis\n'
          'The system processes the uploaded image using '
          'its trained image detection model to identify '
          'and count the milkfish fry.\n\n'
          'STEP 3: View Analysis Results\n'
          'Review the estimated number of detected fry '
          'and the calculated density result.\n\n'
          'STEP 4: Check Analysis History\n'
          'View your previous analysis records whenever '
          'you need to review them.',
);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'how',
                      child: Text('How It Works'),
                    ),
                    PopupMenuItem(
                      value: 'about',
                      child: Text('About'),
                    ),
                    PopupMenuItem(
                      value: '/login',
                      child: Text('Log In'),
                    ),
                    PopupMenuItem(
                      value: '/register',
                      child: Text('Register'),
                    ),
                  ],
                )
              else ...[
                _navItem('Home', true, () {}),
                 
_navItem(
  'How It Works',
  false,
  () => _showInfo(
    context,
    'How It Works',
    'How to Use FryCount:\n\n'
        'STEP 1: Upload an Image\n'
        'Select a clear image containing milkfish fry '
        'from your device.\n\n'
        'STEP 2: AI Image Analysis\n'
        'The system processes the uploaded image using '
        'its trained image detection model to identify '
        'and count the milkfish fry.\n\n'
        'STEP 3: View Analysis Results\n'
        'Review the estimated number of detected fry '
        'and the calculated density result.\n\n'
        'STEP 4: Check Analysis History\n'
        'View your previous analysis records whenever '
        'you need to review them.',
  ),
),

               
_navItem(
  'About',
  false,
  () => _showInfo(
    context,
    'About FryCount',
    'FryCount is a Milkfish Fry Counting and Density '
        'Estimation System that uses image processing '
        'technology to estimate the number and density '
        'of milkfish fry from uploaded images.\n\n'
        'Main Functions:\n'
        '• Upload milkfish fry images.\n'
        '• Automatically detect and count fry.\n'
        '• Estimate fry density based on image analysis.\n\n'
        'Target Users:\n'
        '• Hatchery Operators\n'
        '• Fish Farmers\n'
        '• Aquaculture Practitioners.',
  ),
),

                const SizedBox(width: 10),
                TextButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/login'),
                  child: const Text(
                    'Log In',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/register'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: brightGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 25,
                      vertical: 16,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Register',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _navItem(
    String title,
    bool active,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: active ? mintGreen : Colors.white,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            Container(
              height: 3,
              width: active ? 48 : 0,
              color: mintGreen,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroContent extends StatelessWidget {
  final bool mobile;

  const _HeroContent({required this.mobile});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: TextStyle(
              color: Colors.white,
              fontSize: mobile ? 36 : 49,
              height: 1.08,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.3,
            ),
            children: const [
              TextSpan(text: 'Count Smarter.\n'),
              TextSpan(text: 'Grow Better. '),
              TextSpan(
                text: 'Milkfish Fry.',
                style: TextStyle(color: mintGreen),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
       Container(
  width: 75,
  height: 5,
  decoration: BoxDecoration(
    color: mintGreen,
    borderRadius: BorderRadius.circular(20),
  ),
),
        const SizedBox(height: 7),
        Text(
          'Upload a fry image to estimate count\n'
          'and density in seconds.',
          style: TextStyle(
            color: Colors.white,
            fontSize: mobile ? 18 : 22,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          children: [
            ElevatedButton.icon(
              onPressed: () =>
                  Navigator.pushNamed(context, '/login'),
              icon: const Icon(
                Icons.add_photo_alternate_outlined,
                size: 27,
              ),
              label: const Text('Get Started'),
              style: ElevatedButton.styleFrom(
                backgroundColor: brightGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 19,
                ),
                textStyle: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
                shape: const StadiumBorder(),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _showInfo(
                context,
                'How It Works',
                '1. Upload a milkfish fry image.\n\n'
                    '2. Analyze the image.\n\n'
                    '3. Review the estimated results.',
              ),
              icon: const Icon(
                Icons.play_arrow_rounded,
                size: 25,
              ),
              label: const Text('How It Works'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(
                  color: Colors.white,
                  width: 2,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
                textStyle: const TextStyle(fontSize: 16),
                shape: const StadiumBorder(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FryPanel extends StatelessWidget {
  final double height;

  const _FryPanel({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: deepTeal,
        border: Border.all(color: Colors.white, width: 4),
        borderRadius: BorderRadius.circular(27),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            HomeScreen.fryImage,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFF168D9A),
              child: Icon(
                Icons.water,
                color: mintGreen,
                size: 100,
              ),
            ),
          ),
          const Positioned(
            top: 28,
            left: 28,
            child: _ScanCorner(top: true, left: true),
          ),
          const Positioned(
            top: 28,
            right: 28,
            child: _ScanCorner(top: true, left: false),
          ),
          const Positioned(
            bottom: 88,
            left: 28,
            child: _ScanCorner(top: false, left: true),
          ),
          const Positioned(
            bottom: 88,
            right: 28,
            child: _ScanCorner(top: false, left: false),
          ),
          Positioned(
            bottom: 15,
            left: 18,
            right: 18,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 13,
              ),
              decoration: BoxDecoration(
                color: deepTeal.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.set_meal_rounded,
                    color: mintGreen,
                    size: 27,
                  ),
                  SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      'Milkfish fry image analysis',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanCorner extends StatelessWidget {
  final bool top;
  final bool left;

  const _ScanCorner({
    required this.top,
    required this.left,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 38,
      height: 38,
      child: CustomPaint(
        painter: _CornerPainter(top: top, left: left),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  final bool top;
  final bool left;

  const _CornerPainter({
    required this.top,
    required this.left,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path();

    if (top && left) {
      path
        ..moveTo(0, size.height)
        ..lineTo(0, 0)
        ..lineTo(size.width, 0);
    } else if (top && !left) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height);
    } else if (!top && left) {
      path
        ..moveTo(0, 0)
        ..lineTo(0, size.height)
        ..lineTo(size.width, size.height);
    } else {
      path
        ..moveTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerPainter oldDelegate) {
    return oldDelegate.top != top || oldDelegate.left != left;
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: creamWhite,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 61,
            color: const Color(0xFF078777),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF11383D),
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF64777A),
              fontSize: 16,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}


class _WaveFooter extends StatelessWidget {
  const _WaveFooter();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 190,
      child: CustomPaint(
        painter: _WavePainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 65, 20, 18),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Fry',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    TextSpan(
                      text: 'Count',
                      style: TextStyle(
                        color: mintGreen,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                style: TextStyle(fontSize: 23),
              ),
              const SizedBox(height: 7),
              const Text(
                'Milkfish Fry Counting and Density Estimation '
                'Using Image Processing',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'AI-Assisted Image Analysis for Aquaculture',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _WavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final aquaPaint = Paint()..color = mintGreen;
    final greenPaint = Paint()..color = brightGreen;
    final darkPaint = Paint()..color = deepTeal;

    final aqua = Path()
      ..moveTo(0, 8)
      ..quadraticBezierTo(
        size.width * 0.25,
        65,
        size.width * 0.5,
        35,
      )
      ..quadraticBezierTo(
        size.width * 0.75,
        0,
        size.width,
        10,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final green = Path()
      ..moveTo(0, 22)
      ..quadraticBezierTo(
        size.width * 0.25,
        75,
        size.width * 0.5,
        43,
      )
      ..quadraticBezierTo(
        size.width * 0.75,
        12,
        size.width,
        24,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final dark = Path()
      ..moveTo(0, 34)
      ..quadraticBezierTo(
        size.width * 0.25,
        82,
        size.width * 0.5,
        52,
      )
      ..quadraticBezierTo(
        size.width * 0.75,
        20,
        size.width,
        34,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(aqua, aquaPaint);
    canvas.drawPath(green, greenPaint);
    canvas.drawPath(dark, darkPaint);
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) => false;
}

void _showInfo(
  BuildContext context,
  String title,
  String message,
) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: creamWhite,
      title: Text(
        title,
        style: const TextStyle(
          color: deepTeal,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Text(
        message,
        style: const TextStyle(
          color: deepTeal,
          height: 1.5,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text(
            'Close',
            style: TextStyle(color: deepTeal),
          ),
        ),
      ],
    ),
  );
}