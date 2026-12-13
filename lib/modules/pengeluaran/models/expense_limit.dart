class ExpenseLimit {
  final String sessionId;
  final double limitAmount;
  final bool notified;

  const ExpenseLimit({
    required this.sessionId,
    required this.limitAmount,
    this.notified = false,
  });

  factory ExpenseLimit.fromMap(Map<String, dynamic> map) {
    return ExpenseLimit(
      sessionId: map['session_id'] as String,
      limitAmount: (map['limit_amount'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {'session_id': sessionId, 'limit_amount': limitAmount};
  }
}
