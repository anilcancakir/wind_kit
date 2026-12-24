import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Helper to wrap widget in MaterialApp with WindTheme
Widget wrapWithTheme(Widget child) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(body: child),
    ),
  );
}

/// Silent error builder — returns an empty box so image load failures do not
/// propagate as unhandled exceptions inside testWidgets.
Widget _silentErrorBuilder(
  BuildContext context,
  Object error,
  StackTrace? stackTrace,
) => const SizedBox.shrink();

/// An image load the test finishes or fails by hand.
class _Load {
  final Completer<ImageInfo> _info = Completer<ImageInfo>();

  late final ImageStreamCompleter stream = OneFrameImageStreamCompleter(
    _info.future,
  );

  void finish(ui.Image image) => _info.complete(ImageInfo(image: image));

  void fail(Object error) => _info.completeError(error);

  /// Hands this load to whoever resolves a provider whose cache key is [key].
  void primeAs(Object key) {
    PaintingBinding.instance.imageCache.putIfAbsent(key, () => stream);
  }
}

/// A provider over a [_Load], or one whose image is already there.
class _TestImage extends ImageProvider<_TestImage> {
  _TestImage({this.cached});

  final ui.Image? cached;
  final _Load load = _Load();

  @override
  Future<_TestImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_TestImage>(this);

  @override
  ImageStreamCompleter loadImage(_TestImage key, ImageDecoderCallback decode) {
    final ui.Image? image = cached;
    if (image == null) return load.stream;

    return OneFrameImageStreamCompleter(
      SynchronousFuture<ImageInfo>(ImageInfo(image: image)),
    );
  }
}

/// A bundle with an empty manifest, so `asset://` resolves without a file.
class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => SynchronousFuture<ByteData>(
    const StandardMessageCodec().encodeMessage(<String, Object>{})!,
  );
}

Future<ui.Image> _pixels(WidgetTester tester) async =>
    (await tester.runAsync(() => createTestImage(width: 40, height: 20)))!;

/// Finishes [load] and draws the frame that shows it.
Future<void> _finish(WidgetTester tester, _Load load) async {
  load.finish(await _pixels(tester));
  await tester.idle();
  await tester.pump();
}

/// Fails [load] with [error] and draws the frame that shows it.
Future<void> _fail(WidgetTester tester, _Load load, Object error) async {
  load.fail(error);
  await tester.idle();
  await tester.pump();
}

const Widget _plate = SizedBox.expand(key: ValueKey('plate'));
final Finder _plateFinder = find.byKey(const ValueKey('plate'));

/// The opacity the fade around the image is at. Scoped to [WImage], since the
/// route around it fades too.
double _fadeValue(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.descendant(
        of: find.byType(WImage),
        matching: find.byType(FadeTransition),
      ),
    )
    .opacity
    .value;

void main() {
  setUp(() {
    WindParser.clearCache();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  group('WImage Widget Tests', () {
    group('Source', () {
      testWidgets('renders network image when src is HTTPS URL', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        expect(find.byType(Image), findsOneWidget);
      });

      testWidgets('renders asset image when src uses asset:// prefix', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(src: 'asset://logo.png', errorBuilder: _silentErrorBuilder),
          ),
        );

        expect(find.byType(Image), findsOneWidget);
        final image = tester.widget<Image>(find.byType(Image));
        expect(image.image, isA<AssetImage>());
      });

      testWidgets('renders from ImageProvider when image param is supplied', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              image: MemoryImage(Uint8List(0)),
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        expect(find.byType(Image), findsOneWidget);
        final image = tester.widget<Image>(find.byType(Image));
        expect(image.image, isA<MemoryImage>());
      });
    });

    group('Object Fit', () {
      testWidgets('defaults to BoxFit.cover when no object-* token', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: 'w-32 h-32',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.fit, equals(BoxFit.cover));
      });

      testWidgets('applies BoxFit.cover for object-cover token', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: 'object-cover',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.fit, equals(BoxFit.cover));
      });

      testWidgets('applies BoxFit.contain for object-contain token', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: 'object-contain',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.fit, equals(BoxFit.contain));
      });

      testWidgets('applies BoxFit.fill for object-fill token', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: 'object-fill',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.fit, equals(BoxFit.fill));
      });

      testWidgets('applies BoxFit.none for object-none token', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: 'object-none',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.fit, equals(BoxFit.none));
      });

      testWidgets('applies BoxFit.scaleDown for object-scale-down token', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: 'object-scale-down',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.fit, equals(BoxFit.scaleDown));
      });
    });

    group('Object Position', () {
      Future<Image> pumpImage(WidgetTester tester, String? className) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: className,
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );
        return tester.widget<Image>(find.byType(Image));
      }

      testWidgets('defaults to Alignment.center when no object-* position', (
        tester,
      ) async {
        final image = await pumpImage(tester, 'w-32 h-32 object-cover');

        expect(image.alignment, equals(Alignment.center));
      });

      testWidgets('defaults to Alignment.center when className is null', (
        tester,
      ) async {
        final image = await pumpImage(tester, null);

        expect(image.alignment, equals(Alignment.center));
      });

      testWidgets('object-top with object-cover aligns the crop to topCenter', (
        tester,
      ) async {
        final image = await pumpImage(
          tester,
          'w-full h-full object-cover object-top',
        );

        expect(image.fit, equals(BoxFit.cover));
        expect(image.alignment, equals(Alignment.topCenter));
      });

      testWidgets(
        'position token order does not matter against the fit token',
        (tester) async {
          final image = await pumpImage(tester, 'object-top object-contain');

          expect(image.fit, equals(BoxFit.contain));
          expect(image.alignment, equals(Alignment.topCenter));
        },
      );

      const positions = <String, Alignment>{
        'object-bottom': Alignment.bottomCenter,
        'object-center': Alignment.center,
        'object-left': Alignment.centerLeft,
        'object-left-bottom': Alignment.bottomLeft,
        'object-left-top': Alignment.topLeft,
        'object-right': Alignment.centerRight,
        'object-right-bottom': Alignment.bottomRight,
        'object-right-top': Alignment.topRight,
        'object-top': Alignment.topCenter,
      };

      for (final entry in positions.entries) {
        testWidgets('maps ${entry.key} to ${entry.value}', (tester) async {
          final image = await pumpImage(tester, 'w-32 h-32 ${entry.key}');

          expect(image.alignment, equals(entry.value));
        });
      }

      testWidgets('applies the alignment to asset and provider images', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Column(
              children: [
                WImage(
                  src: 'asset://logo.png',
                  className: 'object-left-top',
                  errorBuilder: _silentErrorBuilder,
                ),
                WImage(
                  image: MemoryImage(Uint8List(0)),
                  className: 'object-right-bottom',
                  errorBuilder: _silentErrorBuilder,
                ),
              ],
            ),
          ),
        );

        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        expect(images[0].alignment, equals(Alignment.topLeft));
        expect(images[1].alignment, equals(Alignment.bottomRight));
      });

      testWidgets('keeps Alignment.center for an unknown object-* token', (
        tester,
      ) async {
        final image = await pumpImage(tester, 'object-nowhere');

        expect(image.alignment, equals(Alignment.center));
      });
    });

    group('Decoration', () {
      testWidgets('wraps with SizedBox when w-32 h-32 tokens are present', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: 'w-32 h-32',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        final sizedBoxes = tester.widgetList<SizedBox>(
          find.ancestor(
            of: find.byType(Image),
            matching: find.byType(SizedBox),
          ),
        );
        expect(sizedBoxes, isNotEmpty);

        final sizedBox = sizedBoxes.first;
        expect(sizedBox.width, equals(128.0));
        expect(sizedBox.height, equals(128.0));
      });

      testWidgets(
        'wraps with AspectRatio when aspect-square token is present',
        (tester) async {
          await tester.pumpWidget(
            wrapWithTheme(
              WImage(
                src: 'https://example.com/x.jpg',
                className: 'aspect-square',
                errorBuilder: _silentErrorBuilder,
              ),
            ),
          );

          expect(
            find.ancestor(
              of: find.byType(Image),
              matching: find.byType(AspectRatio),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'wraps with Opacity at 0.75 when opacity-75 token is present',
        (tester) async {
          await tester.pumpWidget(
            wrapWithTheme(
              WImage(
                src: 'https://example.com/x.jpg',
                className: 'opacity-75',
                errorBuilder: _silentErrorBuilder,
              ),
            ),
          );

          final opacityWidgets = tester.widgetList<Opacity>(
            find.ancestor(
              of: find.byType(Image),
              matching: find.byType(Opacity),
            ),
          );
          expect(opacityWidgets, isNotEmpty);
          expect(opacityWidgets.first.opacity, closeTo(0.75, 0.01));
        },
      );

      testWidgets('wraps with ClipRRect when rounded-lg token is present', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              className: 'rounded-lg',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        expect(
          find.ancestor(
            of: find.byType(Image),
            matching: find.byType(ClipRRect),
          ),
          findsOneWidget,
        );
      });

      testWidgets('sets semanticLabel from alt parameter', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              src: 'https://example.com/x.jpg',
              alt: 'avatar',
              errorBuilder: _silentErrorBuilder,
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.semanticLabel, equals('avatar'));
      });
    });

    group('Validation', () {
      testWidgets(
        'throws AssertionError when neither src nor image is provided',
        (tester) async {
          expect(() => WImage(), throwsAssertionError);
        },
      );
    });
  });

  group('WImage placeholder', () {
    testWidgets('shows until the first frame of an image provider', (
      tester,
    ) async {
      final _TestImage provider = _TestImage();
      await tester.pumpWidget(
        wrapWithTheme(
          WImage(image: provider, className: 'w-32 h-16', placeholder: _plate),
        ),
      );

      expect(_plateFinder, findsOneWidget);

      await _finish(tester, provider.load);

      expect(_plateFinder, findsNothing);
      expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    });

    testWidgets('shows before the first byte of a network image', (
      tester,
    ) async {
      final _Load load = _Load()
        ..primeAs(const NetworkImage('https://example.com/a.jpg'));
      await tester.pumpWidget(
        wrapWithTheme(
          const WImage(
            src: 'https://example.com/a.jpg',
            className: 'w-32 h-16',
            placeholder: _plate,
          ),
        ),
      );

      expect(_plateFinder, findsOneWidget);

      await _finish(tester, load);

      expect(_plateFinder, findsNothing);
    });

    testWidgets('shows until the first frame of an asset image', (
      tester,
    ) async {
      final _EmptyBundle bundle = _EmptyBundle();
      final _Load load = _Load()
        ..primeAs(AssetBundleImageKey(bundle: bundle, name: 'a.png', scale: 1));
      await tester.pumpWidget(
        wrapWithTheme(
          DefaultAssetBundle(
            bundle: bundle,
            child: const WImage(
              src: 'asset://a.png',
              className: 'w-32 h-16',
              placeholder: _plate,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(_plateFinder, findsOneWidget);

      await _finish(tester, load);

      expect(_plateFinder, findsNothing);
    });

    testWidgets('fills the same box as the image while it fades', (
      tester,
    ) async {
      final _TestImage provider = _TestImage();
      await tester.pumpWidget(
        wrapWithTheme(
          Center(
            child: WImage(
              image: provider,
              className: 'w-32 h-16 rounded-lg duration-200',
              placeholder: _plate,
            ),
          ),
        ),
      );
      final Rect before = tester.getRect(find.byType(WImage));

      await _finish(tester, provider.load);
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.getRect(find.byType(WImage)), before);
      expect(tester.getRect(_plateFinder), before);
      expect(tester.getRect(find.byType(RawImage)), before);
      expect(
        find.ancestor(of: _plateFinder, matching: find.byType(ClipRRect)),
        findsOneWidget,
      );
    });

    testWidgets('takes the size of the image during the fade when unsized', (
      tester,
    ) async {
      final _TestImage provider = _TestImage();
      await tester.pumpWidget(
        wrapWithTheme(
          Center(
            child: WImage(
              image: provider,
              className: 'duration-200',
              placeholder: const SizedBox(
                key: ValueKey('plate'),
                width: 90,
                height: 90,
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(WImage)), const Size(90, 90));

      await _finish(tester, provider.load);

      expect(tester.getSize(find.byType(WImage)), const Size(40, 20));
      expect(tester.getSize(_plateFinder), const Size(40, 20));
    });

    testWidgets('yields to an own loadingBuilder on every path', (
      tester,
    ) async {
      Widget own(BuildContext _, Widget _, ImageChunkEvent? _) =>
          const Text('own');
      final List<Widget> images = <Widget>[
        WImage(image: _TestImage(), placeholder: _plate, loadingBuilder: own),
        WImage(
          src: 'asset://a.png',
          placeholder: _plate,
          loadingBuilder: own,
          errorBuilder: _silentErrorBuilder,
        ),
        WImage(
          src: 'https://example.com/a.jpg',
          placeholder: _plate,
          loadingBuilder: own,
          errorBuilder: _silentErrorBuilder,
        ),
      ];

      for (final Widget image in images) {
        await tester.pumpWidget(wrapWithTheme(image));

        expect(tester.widget<Image>(find.byType(Image)).loadingBuilder, own);
        expect(_plateFinder, findsNothing);
      }
    });

    testWidgets('gives way to the errorBuilder when the load fails', (
      tester,
    ) async {
      final _TestImage provider = _TestImage();
      await tester.pumpWidget(
        wrapWithTheme(
          WImage(
            image: provider,
            placeholder: _plate,
            errorBuilder: (_, _, _) => const Text('broken'),
          ),
        ),
      );

      await _fail(tester, provider.load, StateError('no image'));

      expect(find.text('broken'), findsOneWidget);
      expect(_plateFinder, findsNothing);
    });

    testWidgets('leaves the error to Flutter without an errorBuilder', (
      tester,
    ) async {
      final _TestImage provider = _TestImage();
      await tester.pumpWidget(
        wrapWithTheme(
          WImage(image: provider, className: 'w-32 h-16', placeholder: _plate),
        ),
      );

      await _fail(tester, provider.load, StateError('no image'));

      expect(tester.takeException(), isStateError);
      expect(find.byType(Placeholder), findsOneWidget);
      expect(_plateFinder, findsNothing);
    });
  });

  group('WImage fade', () {
    Future<_TestImage> pumpPending(
      WidgetTester tester,
      String className, {
      Widget? placeholder = _plate,
    }) async {
      final _TestImage provider = _TestImage();
      await tester.pumpWidget(
        wrapWithTheme(
          WImage(
            image: provider,
            className: className,
            placeholder: placeholder,
          ),
        ),
      );
      return provider;
    }

    testWidgets('runs over the duration of the className', (tester) async {
      final _TestImage provider = await pumpPending(tester, 'duration-200');

      await _finish(tester, provider.load);
      expect(_fadeValue(tester), 0);
      expect(_plateFinder, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      expect(_fadeValue(tester), closeTo(0.5, 0.01));
      expect(_plateFinder, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 101));
      expect(_fadeValue(tester), 1);
      await tester.pump();
      expect(_plateFinder, findsNothing);
    });

    testWidgets('follows the ease of the className', (tester) async {
      final _TestImage provider = await pumpPending(
        tester,
        'duration-200 ease-out',
      );

      await _finish(tester, provider.load);
      await tester.pump(const Duration(milliseconds: 100));

      expect(_fadeValue(tester), closeTo(Curves.easeOut.transform(0.5), 0.01));
    });

    testWidgets('runs without a placeholder', (tester) async {
      final _TestImage provider = await pumpPending(
        tester,
        'duration-200',
        placeholder: null,
      );

      await _finish(tester, provider.load);
      await tester.pump(const Duration(milliseconds: 100));

      expect(_fadeValue(tester), closeTo(0.5, 0.01));
    });

    testWidgets('is left out without a duration', (tester) async {
      await pumpPending(tester, 'w-32 h-16', placeholder: null);

      expect(tester.widget<Image>(find.byType(Image)).frameBuilder, isNull);
    });

    testWidgets('cuts in under disableAnimations', (tester) async {
      final _TestImage provider = _TestImage();
      await tester.pumpWidget(
        wrapWithTheme(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: WImage(
              image: provider,
              className: 'duration-200',
              placeholder: _plate,
            ),
          ),
        ),
      );

      await _finish(tester, provider.load);

      expect(_fadeValue(tester), 1);
      expect(_plateFinder, findsNothing);
    });

    testWidgets('cuts in under iOS Reduce Motion', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final _TestImage provider = await pumpPending(tester, 'duration-200');

      await _finish(tester, provider.load);

      expect(_fadeValue(tester), 1);
      expect(_plateFinder, findsNothing);
    });

    testWidgets('shows an already loaded image at once', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WImage(
            image: _TestImage(cached: await _pixels(tester)),
            className: 'duration-200',
            placeholder: _plate,
          ),
        ),
      );

      expect(_fadeValue(tester), 1);
      expect(_plateFinder, findsNothing);
    });

    testWidgets('starts over for a new source', (tester) async {
      final _TestImage first = await pumpPending(tester, 'duration-200');
      await _finish(tester, first.load);
      await tester.pumpAndSettle();

      final _TestImage second = await pumpPending(tester, 'duration-200');
      expect(_plateFinder, findsOneWidget);
      expect(_fadeValue(tester), 0);

      await _finish(tester, second.load);
      await tester.pump(const Duration(milliseconds: 100));

      expect(_fadeValue(tester), closeTo(0.5, 0.01));
    });

    testWidgets('keeps the image mounted when a state brings the duration', (
      tester,
    ) async {
      final _TestImage provider = _TestImage();
      Widget build(Set<String> states) => wrapWithTheme(
        WImage(
          image: provider,
          className: 'selected:duration-200',
          states: states,
        ),
      );
      await tester.pumpWidget(build(const {}));
      final Element before = tester.element(find.byType(RawImage));

      await tester.pumpWidget(build(const {'selected'}));

      expect(tester.element(find.byType(RawImage)), same(before));
    });
  });

  group('WImage callbacks', () {
    testWidgets('calls onLoaded once, after the frame', (tester) async {
      final _TestImage provider = _TestImage();
      final List<SchedulerPhase> calls = <SchedulerPhase>[];
      Widget build(String alt) => wrapWithTheme(
        WImage(
          image: provider,
          alt: alt,
          onLoaded: () => calls.add(SchedulerBinding.instance.schedulerPhase),
        ),
      );
      await tester.pumpWidget(build('a'));
      await tester.pump();
      expect(calls, isEmpty);

      await _finish(tester, provider.load);
      await tester.pump();
      await tester.pumpWidget(build('b'));
      await tester.pump();

      expect(calls, <SchedulerPhase>[SchedulerPhase.postFrameCallbacks]);
    });

    testWidgets('lets onLoaded call setState for a cached image', (
      tester,
    ) async {
      final ui.Image pixels = await _pixels(tester);
      final _TestImage provider = _TestImage(cached: pixels);
      int loaded = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                Text('loaded $loaded'),
                WImage(
                  image: provider,
                  onLoaded: () => setState(() => loaded++),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('loaded 1'), findsOneWidget);
    });

    testWidgets('does not restart the fade when onLoaded is taken away', (
      tester,
    ) async {
      final _TestImage provider = _TestImage();
      bool loaded = false;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (context, setState) => WImage(
              image: provider,
              className: 'duration-200',
              onLoaded: loaded ? null : () => setState(() => loaded = true),
            ),
          ),
        ),
      );

      await _finish(tester, provider.load);
      await tester.pump(const Duration(milliseconds: 100));

      expect(loaded, isTrue);
      expect(_fadeValue(tester), closeTo(0.5, 0.01));
    });

    testWidgets('calls onLoaded again for a new source', (tester) async {
      final ui.Image pixels = await _pixels(tester);
      int loaded = 0;
      Widget build(ImageProvider provider) =>
          wrapWithTheme(WImage(image: provider, onLoaded: () => loaded++));

      await tester.pumpWidget(build(_TestImage(cached: pixels.clone())));
      await tester.pump();
      await tester.pumpWidget(build(_TestImage(cached: pixels.clone())));
      await tester.pump();

      expect(loaded, 2);
    });

    testWidgets('counts an equal load of a rebuilt provider as one source', (
      tester,
    ) async {
      final _TestImage inner = _TestImage(cached: await _pixels(tester));
      int loaded = 0;
      Widget build() => wrapWithTheme(
        // A ResizeImage built here is unequal to the one before it.
        WImage(image: ResizeImage(inner, width: 10), onLoaded: () => loaded++),
      );

      await tester.pumpWidget(build());
      await tester.pumpAndSettle();
      await tester.pumpWidget(build());
      await tester.pumpAndSettle();

      expect(loaded, 1);
    });

    testWidgets('calls nothing after unmount', (tester) async {
      final _TestImage provider = _TestImage();
      int loaded = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WImage(
            image: provider,
            onLoaded: () => loaded++,
            errorBuilder: _silentErrorBuilder,
          ),
        ),
      );

      await tester.pumpWidget(wrapWithTheme(const SizedBox()));
      await _finish(tester, provider.load);
      await tester.pump();

      expect(loaded, 0);
    });

    testWidgets('calls onError once, after the frame', (tester) async {
      final _TestImage provider = _TestImage();
      final List<(Object, SchedulerPhase)> calls = [];
      Widget build(String alt) => wrapWithTheme(
        WImage(
          image: provider,
          alt: alt,
          errorBuilder: _silentErrorBuilder,
          onError: (error, stackTrace) =>
              calls.add((error, SchedulerBinding.instance.schedulerPhase)),
        ),
      );
      await tester.pumpWidget(build('a'));

      final StateError error = StateError('no image');
      await _fail(tester, provider.load, error);
      await tester.pump();
      await tester.pumpWidget(build('b'));
      await tester.pump();

      expect(calls, [(error, SchedulerPhase.postFrameCallbacks)]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('keeps the Flutter error report when only onError is given', (
      tester,
    ) async {
      final List<FlutterErrorDetails> reports = <FlutterErrorDetails>[];
      final FlutterExceptionHandler? original = FlutterError.onError;

      for (final bool listens in <bool>[false, true]) {
        final _TestImage provider = _TestImage();
        int failed = 0;
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              key: ValueKey(listens),
              image: provider,
              onError: listens ? (_, _) => failed++ : null,
            ),
          ),
        );
        FlutterError.onError = reports.add;
        try {
          await _fail(tester, provider.load, StateError('no image'));
          await tester.pump();
        } finally {
          FlutterError.onError = original;
        }
        expect(failed, listens ? 1 : 0);
      }

      expect(reports, hasLength(2));
      expect(reports[1].library, reports[0].library);
      expect(reports[1].context.toString(), reports[0].context.toString());
      expect(reports[1].silent, reports[0].silent);
    });
  });

  group('WImage frameBuilder', () {
    Widget own(BuildContext context, Widget child, int? frame, bool sync) =>
        Column(children: [Text('frame $frame'), child]);

    testWidgets('is passed through on every path and owns the look', (
      tester,
    ) async {
      final List<Widget> images = <Widget>[
        WImage(
          image: _TestImage(),
          className: 'duration-200',
          placeholder: _plate,
          frameBuilder: own,
        ),
        WImage(
          src: 'asset://a.png',
          frameBuilder: own,
          errorBuilder: _silentErrorBuilder,
        ),
        WImage(
          src: 'https://example.com/a.jpg',
          frameBuilder: own,
          errorBuilder: _silentErrorBuilder,
        ),
      ];

      for (final Widget image in images) {
        await tester.pumpWidget(wrapWithTheme(image));

        expect(tester.widget<Image>(find.byType(Image)).frameBuilder, own);
        expect(_plateFinder, findsNothing);
      }
    });
  });

  group('WImage semantics', () {
    testWidgets('announces one of placeholder and image, never both', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        final _TestImage provider = _TestImage();
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              image: provider,
              alt: 'photo',
              className: 'w-32 h-16 duration-200',
              placeholder: Semantics(
                label: 'waiting',
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        expect(find.semantics.byLabel('waiting'), findsOne);
        expect(find.semantics.byLabel('photo'), findsNothing);

        await _finish(tester, provider.load);

        expect(find.semantics.byLabel('waiting'), findsNothing);
        expect(find.semantics.byLabel('photo'), findsOne);
      } finally {
        handle.dispose();
      }
    });
  });
}
