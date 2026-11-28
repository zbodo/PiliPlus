import 'dart:math' show min;

import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/models/dynamics/up.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/live_follow/view.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class UpPanel extends StatefulWidget {
  const UpPanel({
    super.key,
    required this.upData,
    required this.dynamicsController,
  });

  final FollowUpModel upData;
  final DynamicsController dynamicsController;

  @override
  State<UpPanel> createState() => _UpPanelState();
}

class _UpPanelState extends State<UpPanel> {
  late final controller = widget.dynamicsController;
  late final isTop = controller.upPanelPosition == UpPanelPosition.top;

  bool _showSplitLive = true;

  void toFollowPage() => Get.to(const LiveFollowPage());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final liveList = widget.upData.liveUsers?.items ?? const <LiveUserItem>[];
    final columnWidth = Grid.smallCardWidth;
    final split = isTop && columnWidth < MediaQuery.sizeOf(context).width / 2;
    final upList = _buildUpList(theme, liveList, split: split);
    if (!isTop) return upList;

    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          if (split)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: min(columnWidth, constraints.maxWidth),
              ),
              child: Row(
                mainAxisSize: .min,
                children: [
                  _buildLiveButton(theme, split: true),
                  if (_showSplitLive && liveList.isNotEmpty)
                    Flexible(
                      child: CustomScrollView(
                        key: const PageStorageKey('dynamicsLiveList'),
                        scrollDirection: .horizontal,
                        primary: false,
                        slivers: [_buildLiveList(theme, liveList)],
                      ),
                    ),
                ],
              ),
            ),
          Expanded(child: upList),
        ],
      ),
    );
  }

  Widget _buildLiveButton(ThemeData theme, {required bool split}) {
    final expanded = split ? _showSplitLive : controller.showLiveUp;
    return InkWell(
      onTap: () => setState(() {
        if (split) {
          _showSplitLive = !expanded;
        } else {
          controller.showLiveUp = !expanded;
        }
      }),
      onLongPress: toFollowPage,
      onSecondaryTap: PlatformUtils.isMobile ? null : toFollowPage,
      child: Container(
        alignment: .center,
        height: isTop ? 76 : 60,
        padding: isTop ? const .only(left: 12, right: 6) : null,
        child: Text.rich(
          textAlign: .center,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.primary),
          TextSpan(
            children: [
              TextSpan(text: 'Live(${widget.upData.liveUsers?.count ?? 0})'),
              if (!isTop) const TextSpan(text: '\n'),
              WidgetSpan(
                alignment: .middle,
                child: Icon(
                  isTop
                      ? (expanded
                            ? Icons.keyboard_arrow_right
                            : Icons.keyboard_arrow_left)
                      : (expanded ? Icons.expand_less : Icons.expand_more),
                  size: isTop ? 14 : 12,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  SliverList _buildLiveList(ThemeData theme, List<LiveUserItem> liveList) =>
      SliverList.builder(
        itemCount: liveList.length,
        itemBuilder: (context, index) => upItemBuild(theme, liveList[index]),
      );

  Widget _buildUpList(
    ThemeData theme,
    List<LiveUserItem> liveList, {
    required bool split,
  }) {
    final upList = widget.upData.upList;
    return NotificationListener<ScrollEndNotification>(
      onNotification: (notification) {
        final metrics = notification.metrics;
        if (metrics.pixels >= metrics.maxScrollExtent - 300) {
          controller.onLoadMore();
        }
        return false;
      },
      child: CustomScrollView(
        scrollDirection: isTop ? .horizontal : .vertical,
        physics: const AlwaysScrollableScrollPhysics(),
        controller: controller.scrollController,
        slivers: [
          if (!split) ...[
            SliverToBoxAdapter(child: _buildLiveButton(theme, split: false)),
            if (controller.showLiveUp && liveList.isNotEmpty)
              _buildLiveList(theme, liveList),
          ],
          SliverToBoxAdapter(
            child: upItemBuild(theme, UpItem(face: '', uname: '全部动态', mid: -1)),
          ),
          SliverToBoxAdapter(
            child: Obx(
              () => upItemBuild(
                theme,
                UpItem(
                  uname: '我',
                  face: controller.accountService.face.value,
                  mid: Accounts.main.mid,
                ),
              ),
            ),
          ),
          if (upList != null && upList.isNotEmpty)
            SliverList.builder(
              itemCount: upList.length,
              itemBuilder: (context, index) =>
                  upItemBuild(theme, upList[index]),
            ),
          if (!isTop) const SliverToBoxAdapter(child: SizedBox(height: 200)),
        ],
      ),
    );
  }

  void _onSelect(UpItem item) {
    item.hasUpdate = false;
    controller.onSelectUp(item.mid);
    setState(() {});
  }

  Widget upItemBuild(ThemeData theme, UpItem item) {
    final currentMid = controller.currentMid;
    final isLive = item is LiveUserItem;
    final isCurrent = isLive || currentMid == item.mid || currentMid == -1;

    final isAll = item.mid == -1;
    void toMemberPage() => Get.toNamed('/member?mid=${item.mid}');

    Widget avatar;
    if (isAll) {
      avatar = DecoratedBox(
        decoration: const BoxDecoration(
          shape: .circle,
          color: Color(0xFF5CB67B),
        ),
        child: Image.asset(
          width: 38,
          height: 38,
          cacheWidth: 38.cacheSize(context),
          Assets.logo2,
          color: Colors.white,
        ),
      );
    } else {
      avatar = Padding(
        padding: const .symmetric(horizontal: 4),
        child: NetworkImgLayer(
          width: 38,
          height: 38,
          src: item.face,
          type: .avatar,
        ),
      );
      if (isLive) {
        avatar = Stack(
          clipBehavior: .none,
          children: [
            avatar,
            Positioned(
              top: isLive && !isTop ? -5 : 0,
              right: -6,
              child: Badge(
                label: const Text(' Live '),
                textColor: theme.colorScheme.onSecondaryContainer,
                backgroundColor: theme.colorScheme.secondaryContainer
                    .withValues(alpha: 0.75),
              ),
            ),
          ],
        );
      } else if (item.hasUpdate ?? false) {
        avatar = Stack(
          clipBehavior: .none,
          children: [
            avatar,
            Positioned(
              top: 0,
              right: 4,
              child: Badge(
                smallSize: 8,
                backgroundColor: theme.colorScheme.primary,
              ),
            ),
          ],
        );
      }
    }

    return SizedBox(
      height: 76,
      width: isTop ? 70 : null,
      child: InkWell(
        onTap: () {
          feedBack();
          if (isLive) {
            PageUtils.toLiveRoom(item.roomId);
          } else {
            _onSelect(item);
          }
        },
        // onDoubleTap: isLive ? () => _onSelect(data) : null,
        onLongPress: !isAll ? toMemberPage : null,
        onSecondaryTap: !isAll && !PlatformUtils.isMobile ? toMemberPage : null,
        child: Opacity(
          opacity: isCurrent ? 1 : 0.6,
          child: Column(
            spacing: 4,
            mainAxisSize: .min,
            mainAxisAlignment: .center,
            children: [
              avatar,
              Padding(
                padding: const .symmetric(horizontal: 4),
                child: Text(
                  isTop ? '${item.uname}\n' : item.uname!,
                  maxLines: 2,
                  textAlign: .center,
                  overflow: .ellipsis,
                  style: TextStyle(
                    color: currentMid == item.mid
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline,
                    height: 1.1,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
