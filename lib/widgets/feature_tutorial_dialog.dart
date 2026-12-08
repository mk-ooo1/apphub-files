import 'package:flutter/material.dart';
import '../utils/theme.dart';

class TutorialStep {
  final String title;
  final String description;
  final IconData icon;

  TutorialStep({
    required this.title,
    required this.description,
    this.icon = Icons.lightbulb_outline,
  });
}

class FeatureTutorialDialog {
  static void show(
    BuildContext context, {
    required String title,
    required IconData icon,
    Color color = AppColors.primary,
    required List<String> steps,
    String? tip,
  }) {
    final tutorialSteps = steps.asMap().entries.map((e) {
      return TutorialStep(
        title: 'Step ${e.key + 1}',
        description: e.value,
        icon: icon,
      );
    }).toList();

    if (tip != null && tip.isNotEmpty) {
      tutorialSteps.add(
        TutorialStep(
          title: '💡 Pro Tip',
          description: tip,
          icon: Icons.stars_rounded,
        ),
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => _TutorialDialogWidget(
        featureTitle: title,
        headerIcon: icon,
        themeColor: color,
        steps: tutorialSteps,
      ),
    );
  }
}

class _TutorialDialogWidget extends StatefulWidget {
  final String featureTitle;
  final IconData headerIcon;
  final Color themeColor;
  final List<TutorialStep> steps;

  const _TutorialDialogWidget({
    required this.featureTitle,
    required this.headerIcon,
    required this.themeColor,
    required this.steps,
  });

  @override
  State<_TutorialDialogWidget> createState() => _TutorialDialogWidgetState();
}

class _TutorialDialogWidgetState extends State<_TutorialDialogWidget> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == widget.steps.length - 1;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titlePadding: EdgeInsets.zero,
      contentPadding: EdgeInsets.zero,
      title: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: widget.themeColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Row(
          children: [
            Icon(widget.headerIcon, color: Colors.white, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Tutorial: ${widget.featureTitle}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
              child: const Text('SKIP', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
      ),
      content: SizedBox(
        width: 380,
        height: 250,
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.steps.length,
                onPageChanged: (idx) => setState(() => _currentPage = idx),
                itemBuilder: (ctx, idx) {
                  final step = widget.steps[idx];
                  return Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: widget.themeColor.withValues(alpha: 0.15),
                          child: Icon(step.icon, color: widget.themeColor, size: 28),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          step.title,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: widget.themeColor),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          step.description,
                          style: const TextStyle(fontSize: 13, height: 1.35, color: Colors.black87),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Page Indicator Dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                widget.steps.length,
                (idx) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _currentPage == idx ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: _currentPage == idx ? widget.themeColor : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      actions: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (_currentPage > 0)
              TextButton(
                onPressed: () {
                  _pageController.previousPage(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                  );
                },
                child: const Text('Back'),
              )
            else
              const SizedBox.shrink(),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: widget.themeColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: Icon(isLastPage ? Icons.check_circle_outline : Icons.arrow_forward, size: 16),
              label: Text(isLastPage ? 'Get Started' : 'Next', style: const TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () {
                if (isLastPage) {
                  Navigator.pop(context);
                } else {
                  _pageController.nextPage(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                  );
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}
