import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

void enableEdgeToEdge() {}

final ValueListenable<({EdgeInsets padding, double keyboard})> browserInsets =
    ValueNotifier((padding: EdgeInsets.zero, keyboard: 0.0));
