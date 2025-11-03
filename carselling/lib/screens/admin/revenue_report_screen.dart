// Revenue report feature has been removed per request. Re-implement from scratch when ready.
import 'package:flutter/material.dart';

class RevenueReportScreen extends StatelessWidget {
  const RevenueReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo doanh thu')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text('Chức năng báo cáo doanh thu đã bị gỡ. Vui lòng tái cấu trúc từ đầu.'),
        ),
      ),
    );
  }
}
