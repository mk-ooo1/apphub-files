import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';

class FixedDeposit {
  final String id;
  final String title;
  final String? bankName;
  final double principal;
  final double interestRate; // Annual interest rate in %
  final String compounding; // 'Yearly', 'Monthly', 'Simple'
  final DateTime startDate;
  final int tenureValue;
  final String tenureUnit; // 'Years', 'Months', 'Days'

  FixedDeposit({
    required this.id,
    required this.title,
    this.bankName,
    required this.principal,
    required this.interestRate,
    this.compounding = 'Yearly',
    required this.startDate,
    required this.tenureValue,
    this.tenureUnit = 'Years',
  });

  DateTime get maturityDate {
    if (tenureUnit == 'Days') {
      return startDate.add(Duration(days: tenureValue));
    } else if (tenureUnit == 'Months') {
      return DateTime(startDate.year, startDate.month + tenureValue, startDate.day);
    } else {
      return DateTime(startDate.year + tenureValue, startDate.month, startDate.day);
    }
  }

  double get tenureInYears {
    if (tenureUnit == 'Days') {
      return tenureValue / 365.0;
    } else if (tenureUnit == 'Months') {
      return tenureValue / 12.0;
    } else {
      return tenureValue.toDouble();
    }
  }

  double get maturityAmount {
    final t = tenureInYears;
    final r = interestRate / 100.0;

    if (compounding == 'Simple') {
      return principal + (principal * r * t);
    } else if (compounding == 'Monthly') {
      final n = 12.0;
      return principal * pow(1 + (r / n), n * t);
    } else {
      // Yearly compounding (default)
      final n = 1.0;
      return principal * pow(1 + (r / n), n * t);
    }
  }

  double get totalInterestEarned => maturityAmount - principal;

  // Live Automatic Accrued Interest to Date
  double get currentAccruedInterest {
    final now = DateTime.now();
    if (now.isBefore(startDate)) return 0.0;
    if (now.isAfter(maturityDate)) return totalInterestEarned;

    final elapsedDays = now.difference(startDate).inDays;
    final elapsedYears = elapsedDays / 365.0;
    final r = interestRate / 100.0;

    if (compounding == 'Simple') {
      return principal * r * elapsedYears;
    } else if (compounding == 'Monthly') {
      final n = 12.0;
      return (principal * pow(1 + (r / n), n * elapsedYears)) - principal;
    } else {
      final n = 1.0;
      return (principal * pow(1 + (r / n), n * elapsedYears)) - principal;
    }
  }

  double get currentValue => principal + currentAccruedInterest;

  bool get isMatured => DateTime.now().isAfter(maturityDate);

  double get progressPercentage {
    final now = DateTime.now();
    if (now.isBefore(startDate)) return 0.0;
    if (now.isAfter(maturityDate)) return 1.0;

    final totalDuration = maturityDate.difference(startDate).inSeconds;
    if (totalDuration <= 0) return 1.0;

    final elapsed = now.difference(startDate).inSeconds;
    return (elapsed / totalDuration).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'bankName': bankName,
      'principal': principal,
      'interestRate': interestRate,
      'compounding': compounding,
      'startDate': Timestamp.fromDate(startDate),
      'tenureValue': tenureValue,
      'tenureUnit': tenureUnit,
    };
  }

  factory FixedDeposit.fromMap(String id, Map<String, dynamic> map) {
    return FixedDeposit(
      id: id,
      title: map['title'] ?? '',
      bankName: map['bankName'],
      principal: (map['principal'] ?? 0.0).toDouble(),
      interestRate: (map['interestRate'] ?? 0.0).toDouble(),
      compounding: map['compounding'] ?? 'Yearly',
      startDate: (map['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      tenureValue: map['tenureValue'] ?? 1,
      tenureUnit: map['tenureUnit'] ?? 'Years',
    );
  }
}
