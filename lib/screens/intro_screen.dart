import 'package:animate_do/animate_do.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../design/design.dart';
import '../services/first_run.dart';
import '../utils/app_device.dart';
import 'sites_home.dart';

/// Three pages that introduce the app, shown once on the first start.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final PageController _pages = PageController();
  int _index = 0;

  bool get _isTv => AppDevice.isTv;

  late final List<_IntroPage> _content = [
    const _IntroPage(
      art: _LogoArt(),
      title: 'Your websites, as apps',
      body:
          'Save any website as a link and open it full screen, '
          'without the browser around it.',
    ),
    _IntroPage(
      art: const _TilesArt(),
      title: 'All your links in one place',
      body: _isTv
          ? 'The Lobby keeps your links together. '
                'Press OK on your remote to open one.'
          : 'The Lobby keeps your links together. '
                'Search them, update them, or tap one to open it.',
    ),
    _IntroPage(
      art: const LbStateIcon(icon: Icons.lock_outline_rounded),
      title: 'Saved on this device',
      body: _storageBody,
    ),
  ];

  String get _storageBody {
    final device = _isTv ? 'TV' : 'phone';
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'Your links stay on this $device, with no account to make. '
          'With Android backup on, they come back if you reinstall the app.';
    }
    return 'Your links stay on this $device, with no account to make.';
  }

  bool get _isLast => _index == _content.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(page, duration: LbMotion.base, curve: LbMotion.ease);
    }
  }

  void _next() => _isLast ? _finish() : _go(_index + 1);

  Future<void> _finish() async {
    await FirstRun.markIntroSeen();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: LbMotion.base,
        pageBuilder: (_, _, _) => const SitesHome(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = _isTv ? LbSpace.tvPage : LbSpace.page;
    return PopScope(
      // Back goes to the previous page; on the first page it leaves the app.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _go(_index - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: _isTv ? 84 : 52,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: pad),
                  child: Row(
                    children: [
                      LbWordmark(fontSize: _isTv ? 26 : 22, showSymbol: _isTv),
                      const Spacer(),
                      if (!_isLast)
                        TextButton(
                          onPressed: _finish,
                          child: const Text('Skip'),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _content.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) =>
                      _IntroPageView(page: _content[i], compact: _isTv),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(pad, LbSpace.sm, pad, LbSpace.xl),
                child: Row(
                  children: [
                    _Dots(count: _content.length, index: _index),
                    const Spacer(),
                    FilledButton(
                      autofocus: true,
                      onPressed: _next,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(140, 48),
                      ),
                      child: Text(_isLast ? 'Get started' : 'Next'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IntroPage {
  const _IntroPage({
    required this.art,
    required this.title,
    required this.body,
  });

  final Widget art;
  final String title;
  final String body;
}

class _IntroPageView extends StatelessWidget {
  const _IntroPageView({required this.page, required this.compact});

  final _IntroPage page;

  /// TV: a 1080p screen is only 540 px tall, so the art gets less room.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final animate = !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    Widget art = SizedBox(
      height: compact ? 120 : 180,
      child: Center(child: page.art),
    );
    Widget text = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            page.title,
            textAlign: TextAlign.center,
            style: compact ? LbType.stateTitle : LbType.title,
          ),
        ),
        const SizedBox(height: LbSpace.sm),
        Text(
          page.body,
          textAlign: TextAlign.center,
          style: LbType.body.copyWith(
            color: LbColors.textSecondary,
            height: 1.6,
          ),
        ),
      ],
    );
    if (animate) {
      art = ZoomIn(duration: LbMotion.slow, child: art);
      text = FadeInUp(
        duration: LbMotion.slow,
        delay: const Duration(milliseconds: 120),
        from: 24,
        child: text,
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: LbSpace.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              art,
              SizedBox(height: compact ? LbSpace.lg : LbSpace.xxl),
              text,
            ],
          ),
        ),
      ),
    );
  }
}

/// Page 1: the LinkBank symbol.
class _LogoArt extends StatelessWidget {
  const _LogoArt();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      height: 160,
      decoration: const BoxDecoration(
        color: LbColors.card,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const LbSymbol(width: 104),
    );
  }
}

/// Page 2: a small fan of site tiles, like the ones in the Lobby.
class _TilesArt extends StatelessWidget {
  const _TilesArt();

  @override
  Widget build(BuildContext context) {
    const size = LbSize.tileLarge;
    Widget tile(String name, String domain, double angle, double dx) =>
        Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.rotate(
            angle: angle,
            child: LbSiteTile(
              name: name,
              domain: domain,
              size: size,
              elevated: true,
            ),
          ),
        );
    return ExcludeSemantics(
      child: SizedBox(
        width: 200,
        height: 120,
        child: Stack(
          alignment: Alignment.center,
          children: [
            tile('News', 'news.example.com', -0.18, -58),
            tile('Mail', 'mail.example.com', 0.18, 58),
            tile('Shop', 'shop.example.com', 0, 0),
          ],
        ),
      ),
    );
  }
}

/// Page position: one dot per page, the current one long and Violet.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Page ${index + 1} of $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: LbMotion.base,
              curve: LbMotion.ease,
              margin: const EdgeInsets.only(right: LbSpace.xs),
              width: i == index ? LbSpace.xl : LbSpace.xs,
              height: LbSpace.xs,
              decoration: BoxDecoration(
                color: i == index ? LbColors.violet : LbColors.textMuted,
                borderRadius: BorderRadius.circular(LbRadius.pill),
              ),
            ),
        ],
      ),
    );
  }
}
