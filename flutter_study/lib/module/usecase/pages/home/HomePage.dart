import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_study/infra/platform/channel/MethodChannelManager.dart';

class HomePage extends HookWidget {
  HomePage();

  // 根据页面名称返回相应的图标
  IconData _getIconForPage(String name) {
    if (name.toLowerCase().contains('animation')) return Icons.animation;
    if (name.toLowerCase().contains('riverpod')) return Icons.hub_outlined;
    if (name.toLowerCase().contains('storage')) return Icons.storage_outlined;
    if (name.toLowerCase().contains('repaint')) return Icons.layers_outlined;
    if (name.toLowerCase().contains('isolate')) return Icons.memory_outlined;
    if (name.toLowerCase().contains('list')) {
      return Icons.list;
    } else if (name.toLowerCase().contains('hitest')) {
      return Icons.touch_app;
    }
    if (name.toLowerCase().contains('provider')) {
      return Icons.share;
    } else if (name.toLowerCase().contains('inherited')) {
      return Icons.widgets_outlined;
    } else if (name.toLowerCase().contains('navigator')) {
      return Icons.route_outlined;
    } else if (name.toLowerCase().contains('mindspace')) {
      return Icons.spa_outlined;
    } else if (name.toLowerCase().contains('canvas') &&
        name.toLowerCase().contains('实用')) {
      return Icons.pie_chart_outline;
    } else if (name.toLowerCase().contains('canvas')) {
      return Icons.brush_outlined;
    } else if (name.toLowerCase().contains('transition')) {
      return Icons.animation;
    } else if (name.toLowerCase().contains('component')) {
      return Icons.widgets_outlined;
    } else if (name.toLowerCase().contains('separator')) {
      return Icons.horizontal_split;
    } else if (name.toLowerCase().contains('key')) {
      return Icons.key;
    } else if (name.toLowerCase().contains('bloc')) {
      return Icons.account_tree_outlined;
    } else if (name.toLowerCase().contains('svg')) {
      return Icons.image_outlined;
    } else if (name.toLowerCase().contains('animate')) {
      return Icons.motion_photos_on_outlined;
    } else if (name.toLowerCase().contains('expanded')) {
      return Icons.open_in_full;
    } else if (name.toLowerCase().contains('tab')) {
      return Icons.tab;
    } else if (name.toLowerCase().contains('dart')) {
      return Icons.code;
    } else if (name.toLowerCase().contains('pigeon')) {
      return Icons.hub_outlined;
    } else if (name.toLowerCase().contains('localization')) {
      return Icons.language_outlined;
    } else {
      return Icons.apps;
    }
  }

  Future<void> _openNativeViewController(BuildContext context) async {
    try {
      await MethodChannelManager.shared.invokeMethod(
        'openNativeViewController',
      );
    } on PlatformException {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('无法打开原生页面')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ValueNotifier<List<Map<String, String>>> datas = useState([
      {"name": "Animation & Transitions", "path": "/animate"},
      {"name": "Riverpod Basics", "path": "/riverprovider"},
      {"name": "Local Storage", "path": "/storage"},
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
        {"name": "Native ViewController"},
      {"name": "Flutter Localization", "path": "/localization"},
      {"name": "List Item Page", "path": "/list_item_page"},
      {"name": "Hitest Page", "path": "/hitest_page"},
      {"name": "Dart Basics", "path": "/dart_related"},
      {"name": "Provider Demo", "path": "/provider"},
      {"name": "Navigator 2.0 Demo", "path": "/navigator_demo"},
      {"name": "InheritedWidget Demo", "path": "/inherited_widget_index"},
      {"name": "Theme Sharing", "path": "/theme_share_example"},
      {"name": "iOS Native Components", "path": "/native_test_page"},
      {"name": "ZHNativeChannel Demo", "path": "/zh_native_channel_demo"},
      {"name": "Pigeon Demo", "path": "/pigeon_demo"},
      {"name": "Canvas Page", "path": "/canvas_page"},
      {"name": "Canvas Examples", "path": "/practical_examples"},
      {"name": "Mindspace Home", "path": "/mindspace_home_page"},
      {"name": "Transition Home", "path": "/transition_home_page"},
      {"name": "Base Component", "path": "/base_component"},
      {"name": "Separator Page", "path": "/separator_page"},
      {"name": "Key Page", "path": "/key_page"},
      {"name": "Bloc Demo", "path": "/bloc"},
      {"name": "Isolate Demo", "path": "/isolate"},
      {"name": "SVG Page", "path": "/svg_page"},
      {"name": "Expanded View", "path": "/expanded"},
      {"name": "Tab Page", "path": "/tab"},
      {"name": "RepaintBoundary Demo", "path": "/repaintboundary"},
    ]);

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const cardColors = [
      Color(0xFF4355B9),
      Color(0xFF167D8D),
      Color(0xFF976035),
      Color(0xFF7654A5),
      Color(0xFF367761),
      Color(0xFFB04E67),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        centerTitle: false,
        titleTextStyle: theme.textTheme.headlineMedium?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
        ),
        toolbarHeight: 76,
      ),
      body: SafeArea(
        top: false,
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 90 + MediaQuery.textScalerOf(context).scale(15) * 4,
          ),
          itemCount: datas.value.length,
          itemBuilder: (context, index) {
            final item = datas.value[index];
            final accent = cardColors[index % cardColors.length];
            return Material(
              color: accent,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [accent, Color.lerp(accent, Colors.black, 0.22)!],
                  ),
                ),
                child: InkWell(
                  onTap: item['path'] == null
                      ? () => _openNativeViewController(context)
                      : () => context.push(item['path']!),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Icon(
                                _getIconForPage(item['name']!),
                                color: Colors.white,
                                size: 23,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              Icons.north_east,
                              size: 16,
                              color: Colors.white70,
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          item['name']!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: Colors.white,
                            fontSize: 15,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
