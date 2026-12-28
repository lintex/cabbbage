import 'package:flutter/material.dart';

class MyTrailing extends StatelessWidget {
  const MyTrailing({super.key, this.text = ''});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 140),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).colorScheme.tertiary),
          ),
        ),
        const SizedBox(
          width: 5,
        ),
        Icon(
          Icons.keyboard_arrow_right,
          color: Theme.of(context).colorScheme.tertiary,
        )
      ],
    );
  }
}
