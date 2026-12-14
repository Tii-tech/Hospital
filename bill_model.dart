class BillItem {
  final String description;
  final double amount;
  final int quantity;

  BillItem({
    required this.description,
    required this.amount,
    this.quantity = 1,
  });

  double get total => amount * quantity;

  Map<String, dynamic> toMap() {
    return {
      'description': description,
      'amount': amount,
      'quantity': quantity,
    };
  }

  factory BillItem.fromMap(Map<String, dynamic> map) {
    return BillItem(
      description: map['description'] ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      quantity: map['quantity'] ?? 1,
    );
  }
}

class PatientBill {
  final String id;
  final String patientId;
  final String diagnosisReason; // શેના માટે બિલ છે / બીમારી / સારવારનું કારણ
  final DateTime date;
  final List<BillItem> items;
  final double discount;
  final String paymentStatus; // 'Paid', 'Pending'
  final String paymentMode; // 'Cash', 'Online / UPI', 'Card'

  PatientBill({
    required this.id,
    required this.patientId,
    required this.diagnosisReason,
    required this.date,
    required this.items,
    this.discount = 0.0,
    this.paymentStatus = 'Paid',
    this.paymentMode = 'Cash',
  });

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.total);
  double get grandTotal => subtotal > discount ? subtotal - discount : 0.0;
}