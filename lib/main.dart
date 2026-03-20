import 'package:flutter/material.dart';
import 'package:hopehoscovn/pagination-multi-thread-load/pagination-multi-thread-load/pages/pagination-multi-thread-load.dart';
void main() async {
  runApp(MyApp());
}
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: PaginationMultiThreadLoad(),
    );
  }
}