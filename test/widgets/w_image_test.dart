import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/wind_fraction_width.dart';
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

/// A provider whose key arrives a turn late, so that a resolved stream has no
/// completer yet and cannot be told apart from the one before it.
class _LateKeyImage extends _TestImage {
  _LateKeyImage({super.cached});

  @override
  Future<_TestImage> obtainKey(ImageConfiguration configuration) =>
      Future<_TestImage>.value(this);
}

/// A provider that records each load, so that a second one can be finished after
/// the first failed.
class _RetryImage extends ImageProvider<_RetryImage> {
  final List<_Load> loads = <_Load>[];

  @override
  Future<_RetryImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_RetryImage>(this);

  @override
  ImageStreamCompleter loadImage(_RetryImage key, ImageDecoderCallback decode) {
    loads.add(_Load());
    return loads.last.stream;
  }
}

/// A provider without `==` whose key is equal from one instance to the next.
class _KeyedImage extends ImageProvider<String> {
  _KeyedImage(this.pixels);

  final ui.Image pixels;

  @override
  Future<String> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<String>('keyed');

  @override
  ImageStreamCompleter loadImage(String key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
        SynchronousFuture<ImageInfo>(ImageInfo(image: pixels.clone())),
      );
}

/// A provider that throws from `obtainKey`, or else from `loadImage`.
class _ThrowingImage extends ImageProvider<Object> {
  _ThrowingImage({required this.atKey});

  final bool atKey;

  @override
  Future<Object> obtainKey(ImageConfiguration configuration) =>
      atKey ? throw StateError('no key') : SynchronousFuture<Object>(this);

  @override
  ImageStreamCompleter loadImage(Object key, ImageDecoderCallback decode) =>
      throw StateError('no load');
}

/// A load that reports byte progress before its frame.
class _ChunkedLoad extends ImageStreamCompleter {
  void chunk() => reportImageChunkEvent(
    const ImageChunkEvent(cumulativeBytesLoaded: 1, expectedTotalBytes: 2),
  );

  void finish(ui.Image image) => setImage(ImageInfo(image: image));
}

/// A bundle with an empty manifest, so `asset://` resolves without a file.
class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => SynchronousFuture<ByteData>(
    const StandardMessageCodec().encodeMessage(<String, Object>{})!,
  );
}

/// A bundle that serves one PNG under any asset key.
class _SquareBundle extends _EmptyBundle {
  _SquareBundle(this.png);

  final ByteData png;

  @override
  Future<ByteData> load(String key) => key == 'AssetManifest.bin'
      ? super.load(key)
      : SynchronousFuture<ByteData>(png);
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

/// Covers the route with another one and comes back to it.
Future<void> _leaveAndReturn(WidgetTester tester) async {
  final NavigatorState navigator = tester.state(find.byType(Navigator));
  navigator.push(
    MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
  );
  await tester.pumpAndSettle();
  navigator.pop();
  await tester.pumpAndSettle();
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

    testWidgets('takes taps until the image is there', (tester) async {
      final _TestImage provider = _TestImage();
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          Center(
            child: WImage(
              image: provider,
              className: 'w-32 h-16 duration-200',
              placeholder: GestureDetector(
                key: const ValueKey('plate'),
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );

      await tester.tap(_plateFinder);

      expect(taps, 1);
      expect(find.byType(RawImage).hitTestable(), findsNothing);

      await _finish(tester, provider.load);

      expect(find.byType(RawImage).hitTestable(), findsOneWidget);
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

    testWidgets('keeps a visible image when the className gains a duration', (
      tester,
    ) async {
      final _TestImage provider = _TestImage();
      Widget build(String className) =>
          wrapWithTheme(WImage(image: provider, className: className));
      await tester.pumpWidget(build(''));
      await _finish(tester, provider.load);

      await tester.pumpWidget(build('duration-200'));

      expect(_fadeValue(tester), 1);
    });

    testWidgets('fades in what a loadingBuilder held back until the frame', (
      tester,
    ) async {
      const String url = 'https://example.com/chunked.jpg';
      final _ChunkedLoad load = _ChunkedLoad();
      PaintingBinding.instance.imageCache.putIfAbsent(
        const NetworkImage(url),
        () => load,
      );
      await tester.pumpWidget(
        wrapWithTheme(
          WImage(
            src: url,
            className: 'duration-200',
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : const Text('loading'),
          ),
        ),
      );
      load.chunk();
      await tester.pump();
      expect(find.text('loading'), findsOneWidget);

      load.finish(await _pixels(tester));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(_fadeValue(tester), closeTo(0.5, 0.01));
    });

    testWidgets('cuts in while tickers are off', (tester) async {
      final _TestImage provider = _TestImage();
      await tester.pumpWidget(
        wrapWithTheme(
          TickerMode(
            enabled: false,
            child: WImage(
              image: provider,
              className: 'duration-200',
              placeholder: _plate,
            ),
          ),
        ),
      );

      await _finish(tester, provider.load);
      await tester.pump();

      expect(_fadeValue(tester), 1);
      expect(_plateFinder, findsNothing);
    });

    testWidgets('adds no fade layer to a placeholder without a duration', (
      tester,
    ) async {
      await pumpPending(tester, 'w-32 h-16');

      expect(
        find.descendant(
          of: find.byType(WImage),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
    });

    testWidgets('keeps the loaded image when a duration comes and goes', (
      tester,
    ) async {
      for (final Widget? placeholder in <Widget?>[_plate, null]) {
        final _TestImage provider = _TestImage();
        Widget build(String className) => wrapWithTheme(
          WImage(
            key: ValueKey(placeholder == null),
            image: provider,
            className: className,
            placeholder: placeholder,
          ),
        );
        await tester.pumpWidget(build('w-32 h-16'));
        await _finish(tester, provider.load);
        await tester.pump();
        final State<Image> state = tester.state(find.byType(Image));
        final Element pixels = tester.element(find.byType(RawImage));

        for (final String className in <String>[
          'w-32 h-16 duration-200',
          'w-32 h-16',
        ]) {
          await tester.pumpWidget(build(className));

          expect(tester.state(find.byType(Image)), same(state));
          expect(
            tester.widget<RawImage>(find.byType(RawImage)).image,
            isNotNull,
          );
          expect(_plateFinder, findsNothing);
          // With no placeholder and no duration there is no frameBuilder, so
          // only the RawImage is built again there.
          if (placeholder != null) {
            expect(tester.element(find.byType(RawImage)), same(pixels));
          }
        }
      }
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
      final ui.Image pixels = await _pixels(tester);
      int loaded = 0;
      Widget build() => wrapWithTheme(
        // Unequal to the one before it, but the cache answers its equal key
        // with the same load.
        WImage(image: _KeyedImage(pixels), onLoaded: () => loaded++),
      );

      await tester.pumpWidget(build());
      await tester.pumpAndSettle();
      await tester.pumpWidget(build());
      await tester.pumpAndSettle();

      expect(loaded, 1);
    });

    testWidgets('calls onLoaded for the retry of a failed load', (
      tester,
    ) async {
      final _RetryImage provider = _RetryImage();
      int loaded = 0;
      int failed = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WImage(
            image: provider,
            errorBuilder: _silentErrorBuilder,
            onLoaded: () => loaded++,
            onError: (_, _) => failed++,
          ),
        ),
      );
      await _fail(tester, provider.loads.single, StateError('offline'));
      await tester.pump();
      // NetworkImage drops a failed load from the cache in the same way.
      PaintingBinding.instance.imageCache.evict(provider);

      await _leaveAndReturn(tester);
      expect(provider.loads, hasLength(2));
      await _finish(tester, provider.loads.last);
      await tester.pump();

      expect((failed, loaded), (1, 1));
    });

    testWidgets('does not call onLoaded again when the route returns', (
      tester,
    ) async {
      final ui.Image pixels = await _pixels(tester);
      for (final _TestImage provider in <_TestImage>[
        _TestImage(cached: pixels.clone()),
        _LateKeyImage(cached: pixels.clone()),
      ]) {
        int loaded = 0;
        await tester.pumpWidget(
          wrapWithTheme(
            WImage(
              key: ValueKey(provider),
              image: provider,
              onLoaded: () => loaded++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _leaveAndReturn(tester);

        expect(loaded, 1, reason: '${provider.runtimeType}');
      }
    });

    testWidgets('adds no error report where an errorBuilder handles it', (
      tester,
    ) async {
      final List<FlutterErrorDetails> reports = <FlutterErrorDetails>[];
      final FlutterExceptionHandler? original = FlutterError.onError;

      for (final bool atKey in <bool>[true, false]) {
        int failed = 0;
        FlutterError.onError = reports.add;
        try {
          await tester.pumpWidget(
            wrapWithTheme(
              WImage(
                key: ValueKey(atKey),
                image: _ThrowingImage(atKey: atKey),
                errorBuilder: _silentErrorBuilder,
                onError: (_, _) => failed++,
              ),
            ),
          );
          await tester.pumpAndSettle();
        } finally {
          FlutterError.onError = original;
        }
        expect(failed, 1, reason: 'atKey: $atKey');
      }

      expect(reports, isEmpty);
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

  group('WImage fraction sizes', () {
    /// Pumps [child] with `asset://square.png` (128x128) loaded, since an
    /// image that is not loaded is 0 x 0.
    Future<void> pumpLoaded(WidgetTester tester, Widget child) async {
      final ByteData png = (await tester.runAsync(() async {
        final ui.Image image = await createTestImage(width: 128, height: 128);
        return (await image.toByteData(format: ui.ImageByteFormat.png))!;
      }))!;
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _SquareBundle(png),
          child: wrapWithTheme(child),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('square.png'),
          tester.element(find.byType(WImage)),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// The image in a loose slot, 800 wide and 120 high, that centres it.
    Widget slot(String className) => Align(
      alignment: Alignment.topLeft,
      child: WDiv(
        className: 'w-full h-30 place-items-center',
        child: WImage(src: 'asset://square.png', className: className),
      ),
    );

    Size pixels(WidgetTester tester) => tester.getSize(find.byType(RawImage));

    for (final (String className, Size size) in [
      ('w-full h-full object-cover', const Size(800, 120)),
      ('w-1/2', const Size(400, 120)),
      ('w-full h-30', const Size(800, 120)),
      ('size-full', const Size(800, 120)),
      ('w-full h-1/2', const Size(800, 60)),
      ('w-full max-w-sm', const Size(384, 120)),
      ('w-full h-full max-h-20', const Size(800, 80)),
    ]) {
      testWidgets('"$className" fills its slot', (tester) async {
        await pumpLoaded(tester, slot(className));

        expect(pixels(tester), size);
      });
    }

    testWidgets('an unbounded width keeps the natural size', (tester) async {
      await pumpLoaded(
        tester,
        const Align(
          alignment: Alignment.topLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [WImage(src: 'asset://square.png', className: 'w-full')],
          ),
        ),
      );

      expect(pixels(tester), const Size(128, 128));
    });

    testWidgets('w-full in a column keeps the aspect of the image', (
      tester,
    ) async {
      await pumpLoaded(
        tester,
        const SingleChildScrollView(
          child: WImage(src: 'asset://square.png', className: 'w-full h-full'),
        ),
      );

      expect(pixels(tester), const Size(800, 800));
    });

    testWidgets('an aspect ratio shapes the full width', (tester) async {
      await pumpLoaded(
        tester,
        const SingleChildScrollView(
          child: WImage(
            src: 'asset://square.png',
            className: 'w-full aspect-video',
          ),
        ),
      );

      expect(pixels(tester), const Size(800, 450));
    });

    testWidgets('a rounded, bordered image is clipped to the box it fills', (
      tester,
    ) async {
      await pumpLoaded(tester, slot('w-full h-full rounded-lg border-2'));

      final Finder clip = find.descendant(
        of: find.byType(WImage),
        matching: find.byType(ClipRRect),
      );
      expect(tester.getSize(find.byType(WImage)), const Size(800, 120));
      expect(tester.getSize(clip), const Size(796, 116));
      expect(pixels(tester), const Size(796, 116));
    });

    testWidgets('the debug trace names the fraction', (tester) async {
      final List<String> logs = [];
      final DebugPrintCallback original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => logs.add('$message');
      try {
        await pumpLoaded(tester, slot('debug w-1/2'));
      } finally {
        debugPrint = original;
      }

      expect(
        logs.join('\n'),
        allOf(contains('WindFractionWidthBox'), contains('w: 0.5')),
      );
    });

    testWidgets('its intrinsic and dry sizes agree with its layout', (
      tester,
    ) async {
      await pumpLoaded(
        tester,
        const Center(
          child: WImage(src: 'asset://square.png', className: 'w-1/2 h-1/2'),
        ),
      );

      final RenderBox box = tester.renderObject(
        find.descendant(
          of: find.byType(WImage),
          matching: find.byType(WindFractionWidthBox),
        ),
      );
      expect(box.size, const Size(400, 300));
      expect(box.getDryLayout(const BoxConstraints()), const Size(128, 128));
      expect(
        box.getDryLayout(const BoxConstraints(maxWidth: 200, maxHeight: 60)),
        const Size(100, 30),
      );
      // An image has no minimum of its own; a square one is at most as wide as
      // the half of the height it is asked for.
      expect(box.getMinIntrinsicWidth(100), 0);
      expect(box.getMaxIntrinsicWidth(100), 50);
      expect(box.getMinIntrinsicHeight(100), 0);
      expect(box.getMaxIntrinsicHeight(100), 50);
    });

    testWidgets('a state that fills keeps the image mounted', (tester) async {
      final _TestImage provider = _TestImage(cached: await _pixels(tester));
      Widget image(Set<String> states) => wrapWithTheme(
        WImage(image: provider, states: states, className: 'selected:w-full'),
      );

      await tester.pumpWidget(image(const {}));
      final State before = tester.state(find.byType(Image));

      await tester.pumpWidget(image(const {'selected'}));

      expect(tester.state(find.byType(Image)), same(before));
    });

    for (final String className in const [
      'md:w-full',
      'md:h-1/2',
      'w-32 md:w-full',
      'w-full md:w-32',
      'dark:w-1/2',
      'h-10 dark:size-full',
    ]) {
      testWidgets('$className coming and going keeps the image mounted', (
        tester,
      ) async {
        final _TestImage provider = _TestImage(cached: await _pixels(tester));
        Widget image({required bool on}) => MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(on ? 900 : 500, 600)),
            child: WindTheme(
              data: WindThemeData(
                syncWithSystem: false,
                brightness: on ? Brightness.dark : Brightness.light,
              ),
              child: Scaffold(
                body: WImage(image: provider, className: className),
              ),
            ),
          ),
        );

        await tester.pumpWidget(image(on: false));
        final State before = tester.state(find.byType(Image));

        await tester.pumpWidget(image(on: true));
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(Image)), same(before));

        await tester.pumpWidget(image(on: false));
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(Image)), same(before));
      });
    }
  });
}
