import 'package:cabbbage/controllers/quote_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class MyFooter extends StatelessWidget {
  const MyFooter({super.key});

  @override
  Widget build(BuildContext context) {
    String quote = '';
    if (Get.isRegistered<QuoteController>()) {
      quote = Get.find<QuoteController>().randomQuote;
    }
    return Container(
      margin: const EdgeInsets.only(top: 50, bottom: 70),
      padding: const EdgeInsets.symmetric(horizontal: 34),
      child: Column(
        children: [
          if (quote.isNotEmpty) ...[
            Text(
              '“$quote”',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Theme.of(context).colorScheme.tertiary,
                fontFamily: '字语相思体',
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "卷",
                style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.tertiary),
              ),
              const SizedBox(width: 9),
              Image.asset(
                'assets/images/logo.png',
                width: 20,
              ),
              const SizedBox(width: 7),
              Text(
                "菜",
                style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.tertiary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
