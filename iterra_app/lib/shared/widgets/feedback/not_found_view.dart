import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';
import '../navigation/app_top_bar.dart';

/// Full screen shown when a route points to something that no longer
/// exists (a listing, a reservation…): a back bar and one line of text.
class NotFoundView extends StatelessWidget {
  const NotFoundView({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const AppTopBar(),
            Expanded(child: Center(child: Text(message, style: context.text.body, textAlign: TextAlign.center))),
          ]),
        ),
      );
}
