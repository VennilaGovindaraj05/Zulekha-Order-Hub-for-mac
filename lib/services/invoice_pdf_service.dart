
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'token_storage.dart';

class InvoicePdfService {
  static const _baseUrl =
      'https://backend.rockcliffegrouperp.co.uk/api';

  static Future<Uint8List> generateInvoice(
    int invoiceId, {
    required String customerId,
  }) async {
    final token = await TokenStorage.getToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception('Please login again.');
    }

    final response = await http.get(
      Uri.parse('$_baseUrl/invoices/$invoiceId'),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Unable to load invoice.');
    }

    final data =
        jsonDecode(response.body) as Map<String, dynamic>;

    final invoice =
        data['invoice'] as Map<String, dynamic>;

    final items =
        (data['items'] as List).cast<Map<String, dynamic>>();

    if (invoice['id'].toString() != '$invoiceId' ||
        invoice['client_id'].toString() != customerId ||
        items.any(
          (i) => i['invoice_id'].toString() != '$invoiceId',
        )) {
      throw Exception('Invoice/customer mismatch.');
    }

    final asset = await rootBundle.load(
      'assets/images/rockcliffe_logo.png',
    );

    final logo = pw.MemoryImage(
      asset.buffer.asUint8List(
        asset.offsetInBytes,
        asset.lengthInBytes,
      ),
    );

    final pdf = pw.Document();

    final bold = pw.TextStyle(
      fontSize: 12,
      color: PdfColors.black,
      fontWeight: pw.FontWeight.bold,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(39.7),
        theme: pw.ThemeData.withFont(
          base: pw.Font.helvetica(),
          bold: pw.Font.helveticaBold(),
        ),
        build: (_) => [
          pw.SizedBox(
            height: 114,
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment:
                  pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Invoice',
                  style: pw.TextStyle(
                    fontSize: 26,
                    color: PdfColors.black,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Image(
                  logo,
                  width: 124.7,
                  height: 98.6,
                  fit: pw.BoxFit.contain,
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 278,
                child: _box(
                  pw.Column(
                    crossAxisAlignment:
                        pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('To:', style: bold),
                      pw.SizedBox(height: 5),

                      pw.Text(
                        _text(invoice['customer_name']),
                        style: bold,
                      ),

                      pw.SizedBox(height: 4),

                      _textWidget(
                        invoice['customer_address'],
                      ),

                      _textWidget(
                        invoice['customer_pincode'],
                      ),
                    ],
                  ),
                ),
              ),

              pw.SizedBox(width: 16),

              pw.Expanded(
                flex: 221,
                child: _box(
                  pw.Column(
                    children: [
                      _row(
                        'Invoice No.',
                        _text(invoice['invoice_number']),
                      ),
                      _row(
                        'Invoice / Tax Date',
                        _date(invoice['invoice_date']),
                      ),
                      _row('Customer Order No.', ''),
                      _row(
                        'Account No.',
                        _text(invoice['customer_code']),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 18),

          pw.TableHelper.fromTextArray(
            headers: [
              'Quantity',
              'Details',
              'Unit Price',
              'VAT',
              'Net Amt',
            ],

            data: items.map((i) {
              return [
                _money(i['qty']),
                '${_text(i['product_name'])} '
                    '(${_text(i['product_code'])})',
                _money(i['unit_price']),
                _text(i['tax_rate']),
                _money(i['line_total']),
              ];
            }).toList(),

            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.grey300,
            ),

            headerStyle: pw.TextStyle(
              fontSize: 11,
              color: PdfColors.black,
              fontWeight: pw.FontWeight.bold,
            ),

            cellStyle: const pw.TextStyle(
              fontSize: 11,
              color: PdfColors.black,
            ),

            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 7,
            ),

            border: pw.TableBorder.all(
              color: PdfColors.grey400,
              width: 0.4,
            ),

            columnWidths: {
              0: const pw.FlexColumnWidth(57),
              1: const pw.FlexColumnWidth(272),
              2: const pw.FlexColumnWidth(68),
              3: const pw.FlexColumnWidth(45),
              4: const pw.FlexColumnWidth(74),
            },

            cellAlignments: {
              0: pw.Alignment.centerRight,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },

            headerAlignment: pw.Alignment.centerRight,

            headerAlignments: {
              1: pw.Alignment.centerLeft,
            },
          ),

          pw.SizedBox(height: 24),

          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment:
                      pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Cases Delivered:',
                      style: bold,
                    ),

                    pw.SizedBox(height: 12),

                    for (final label in [
                      'Bank:',
                      'Account Name:',
                      'Account No:',
                      'Sort Code:',
                      'IBAN:',
                    ])
                      pw.Padding(
                        padding:
                            const pw.EdgeInsets.only(bottom: 3),
                        child: _textWidget(label),
                      ),
                  ],
                ),
              ),

              pw.SizedBox(width: 15),

              pw.SizedBox(
                width: 235,
                child: pw.Column(
                  children: [
                    _row(
                      'Total Net Amount',
                      _money(invoice['subtotal']),
                    ),

                    if ((double.tryParse(
                              _text(invoice['discount']),
                            ) ??
                            0) !=
                        0)
                      _row(
                        'Discount',
                        _money(invoice['discount']),
                      ),

                    _row('Carriage Net', ''),

                    _row(
                      'Total VAT Amount',
                      _money(invoice['tax_amount']),
                    ),

                    pw.Divider(
                      color: PdfColors.black,
                      thickness: 0.8,
                    ),

                    _row(
                      'Invoice Total £',
                      _money(invoice['total']),
                      isTotal: true,
                    ),
                  ],
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 45),

          pw.Row(
            children: [
              for (final label in ['Signature', 'Print'])
                pw.Expanded(
                  child: pw.Padding(
                    padding:
                        const pw.EdgeInsets.only(right: 25),
                    child: pw.Column(
                      crossAxisAlignment:
                          pw.CrossAxisAlignment.start,
                      children: [
                        pw.Divider(
                          color: PdfColors.black,
                          thickness: 0.7,
                        ),
                        _textWidget(label),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _box(pw.Widget child) {
    return pw.Container(
      constraints: const pw.BoxConstraints(
        minHeight: 130,
      ),
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(
          color: PdfColors.black,
          width: 0.7,
        ),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: child,
    );
  }

  static pw.Widget _textWidget(dynamic value) {
    return pw.Text(
      _text(value),
      style: const pw.TextStyle(
        fontSize: 11,
        color: PdfColors.black,
      ),
    );
  }

  static String _text(dynamic value) {
    return value?.toString() ?? '';
  }

  static String _money(dynamic value) {
    return double.tryParse(_text(value))
            ?.toStringAsFixed(2) ??
        '';
  }

  static String _date(dynamic value) {
    final d = DateTime.tryParse(_text(value));

    if (d == null) return '';

    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  static pw.Widget _row(
    String label,
    String value, {
    bool isTotal = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 5,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: isTotal ? 13 : 11,
                color: PdfColors.black,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),

          pw.SizedBox(width: 5),

          pw.Expanded(
            flex: 5,
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: isTotal ? 13 : 11,
                color: PdfColors.black,
                fontWeight: isTotal
                    ? pw.FontWeight.bold
                    : pw.FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
