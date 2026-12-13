import 'package:flutter/material.dart';

class BillLineItem {
  final String name;
  final String hsnCode;
  final double qty;
  final String unit;
  final double baseRate;
  final double gstPercent;
  final String? itemDescription;

  BillLineItem({
    required this.name,
    required this.hsnCode,
    required this.qty,
    required this.unit,
    required this.baseRate,
    required this.gstPercent,
    this.itemDescription,
  });

  double get taxableAmount => qty * baseRate;
  double get gstAmount => taxableAmount * (gstPercent / 100.0);
  double get lineTotal => taxableAmount + gstAmount;
}

class InvoiceData {
  final String invoiceNumber;
  final String invoiceDate;
  final String voucherType;
  final bool isCancelled;

  final String companyName;
  final String companyAddress;
  final String companyCity;
  final String companyPin;
  final String companyState;
  final int companyStateCode;
  final String companyGstin;
  final String companyPan;
  final String companyPhone;
  final String companyEmail;
  final String companyBankName;
  final String companyAccountNo;
  final String companyIfsc;
  final String companyUpiId;

  final String buyerName;
  final String buyerAddress;
  final String buyerCity;
  final String buyerPin;
  final String buyerState;
  final int buyerStateCode;
  final String buyerGstin;
  final String buyerPhone;

  final List<BillLineItem> items;
  final String remarks;
  final String? paymentMode;
  final String? transportName;
  final String? vehicleNo;
  final String? lrNo;
  final String? ewayBillNo;
  final String? irnNo;

  final int templateIndex;
  final bool showBankDetails;
  final bool showHsnSummary;
  final String customDeclaration;
  final String customSignatoryLabel;
  final AssetImage? qrImage;

  InvoiceData({
    required this.invoiceNumber,
    required this.invoiceDate,
    required this.voucherType,
    this.isCancelled = false,
    required this.companyName,
    required this.companyAddress,
    this.companyCity = '',
    this.companyPin = '',
    required this.companyState,
    required this.companyStateCode,
    required this.companyGstin,
    this.companyPan = '',
    this.companyPhone = '',
    this.companyEmail = '',
    this.companyBankName = '',
    this.companyAccountNo = '',
    this.companyIfsc = '',
    this.companyUpiId = '',
    required this.buyerName,
    required this.buyerAddress,
    this.buyerCity = '',
    this.buyerPin = '',
    required this.buyerState,
    required this.buyerStateCode,
    required this.buyerGstin,
    this.buyerPhone = '',
    required this.items,
    this.remarks = '',
    this.paymentMode,
    this.transportName,
    this.vehicleNo,
    this.lrNo,
    this.ewayBillNo,
    this.irnNo,
    this.templateIndex = 0,
    this.showBankDetails = true,
    this.showHsnSummary = true,
    this.customDeclaration =
        'We declare that this invoice shows the actual price of the goods described and that all particulars are true and correct.',
    this.customSignatoryLabel = 'Authorised Signatory',
    this.qrImage,
  });

  bool get isInterState => companyStateCode != buyerStateCode;

  double get totalTaxable => items.fold(0.0, (sum, item) => sum + item.taxableAmount);
  double get totalGst => items.fold(0.0, (sum, item) => sum + item.gstAmount);
  double get totalCgst => isInterState ? 0.0 : totalGst / 2.0;
  double get totalSgst => isInterState ? 0.0 : totalGst / 2.0;
  double get totalIgst => isInterState ? totalGst : 0.0;
  double get grandTotal => totalTaxable + totalGst;
}
