import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/theme/folio_theme.dart';

/// 与作品详情页一致的评分胶囊。
class RatingChip extends StatelessWidget {
  const RatingChip({super.key, required this.rating, this.compact = false});

  final WorkRating rating;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final logo = rating.logoAsset;
    final pad = compact ? 5.0 : 8.0;
    final font = compact ? 10.0 : 12.0;
    final gap = compact ? 3.0 : 5.0;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: pad, vertical: compact ? 2 : 4),
      decoration: BoxDecoration(
        color: const Color(0x0AFFFFFF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: FolioColors.lineStrong),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (logo != null) ...[
            _ProviderLogo(asset: logo, height: compact ? 10 : 14),
            SizedBox(width: gap),
          ] else
            Padding(
              padding: EdgeInsets.only(right: gap),
              child: Text(
                rating.label,
                style: TextStyle(fontSize: font, color: FolioColors.inkMuted),
              ),
            ),
          Text(
            rating.display,
            style: TextStyle(fontSize: font, color: FolioColors.ink),
          ),
        ],
      ),
    );
  }
}

class _ProviderLogo extends StatelessWidget {
  const _ProviderLogo({required this.asset, required this.height});

  final String asset;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (asset.endsWith('.svg')) {
      return SvgPicture.asset(asset, height: height);
    }
    return Image.asset(asset, height: height);
  }
}
