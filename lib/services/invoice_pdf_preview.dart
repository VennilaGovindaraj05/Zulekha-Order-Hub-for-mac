import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../services/invoice_pdf_service.dart';

class InvoicePdfPreview extends StatefulWidget {
  const InvoicePdfPreview({super.key, required this.invoiceId, required this.customerId, required this.invoiceNumber});
  final int invoiceId;
  final String customerId;
  final String invoiceNumber;
  @override
  State<InvoicePdfPreview> createState() => _InvoicePdfPreviewState();
}
class _InvoicePdfPreviewState extends State<InvoicePdfPreview> {
  late Future<Uint8List> _pdf;
  @override
  void initState() { super.initState(); _pdf = InvoicePdfService.generateInvoice(widget.invoiceId, customerId: widget.customerId); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Invoice Preview')),
    body: FutureBuilder<Uint8List>(future: _pdf, builder: (context, snapshot) {
      if (snapshot.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Unable to load invoice PDF.'), TextButton(onPressed: () => setState(() { _pdf = InvoicePdfService.generateInvoice(widget.invoiceId, customerId: widget.customerId); }), child: const Text('Retry'))]));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      return PdfPreview(build: (_) async => snapshot.data!, initialPageFormat: PdfPageFormat.a4, canChangePageFormat: false, canChangeOrientation: false, canDebug: false, allowPrinting: true, allowSharing: true, pdfFileName: 'Invoice_${widget.invoiceNumber}.pdf');
    }),
  );
}
