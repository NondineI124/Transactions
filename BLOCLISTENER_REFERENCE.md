# BlocListener for TransactionForm - Standalone Reference

This file shows the **BlocListener** implementation for integrating AI extraction with a manual transaction form.  
You can copy this into your existing TransactionForm's `build()` method.

---

## Complete BlocListener Implementation

```dart
BlocListener<TransactionBloc, TransactionState>(
  // ═══════════════════════════════════════════════════════════════════════
  // LISTENER: Handles AI extraction states and updates form accordingly
  // ═══════════════════════════════════════════════════════════════════════
  listener: (context, state) {
    debugPrint('[FORM] BlocListener received state: ${state.runtimeType}');

    // ───────────────────────────────────────────────────────────────────
    // STATE 1: Loading - Show progress and disable interactions
    // ───────────────────────────────────────────────────────────────────
    if (state is AIExtracting) {
      debugPrint('[FORM] Extraction in progress...');
      setState(() {
        _isExtracting = true;
        _errorMessage = null;
      });
    }

    // ───────────────────────────────────────────────────────────────────
    // STATE 2: Success - Populate form fields from extracted data
    // ───────────────────────────────────────────────────────────────────
    else if (state is AIExtracted) {
      debugPrint('[FORM] Successfully extracted: ${state.data.itemName}');
      
      // Map required fields
      _itemNameController.text = state.data.itemName;
      _amountController.text = state.data.totalAmount.toStringAsFixed(2);
      _advancePaidController.text = state.data.advancePaid.toStringAsFixed(2);
      _balanceDueController.text = state.data.balanceDue.toStringAsFixed(2);

      // Handle nullable quantity field (null-safe)
      if (state.data.quantity != null) {
        _quantityController.text = state.data.quantity!.toStringAsFixed(2);
      } else {
        _quantityController.text = '';
      }

      // Handle nullable unit field (null-safe)
      if (state.data.unit != null && state.data.unit!.isNotEmpty) {
        _unitController.text = state.data.unit!;
      } else {
        _unitController.text = '';
      }

      // Update currency and clear errors via setState
      setState(() {
        _selectedCurrency = state.data.currency.toUpperCase();
        _errorMessage = null; // Clear previous errors
        _isExtracting = false;
      });

      // Show success confirmation
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Extraction complete: ${state.data.itemName}',
              style: const TextStyle(color: DesignSystem.white),
            ),
            backgroundColor: DesignSystem.emeraldGreen,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }

    // ───────────────────────────────────────────────────────────────────
    // STATE 3: Error - Show error message and enable retry
    // ───────────────────────────────────────────────────────────────────
    else if (state is TransactionError) {
      debugPrint('[FORM] Extraction error: ${state.message}');
      
      setState(() {
        _isExtracting = false;
        _errorMessage = state.message;
      });

      // Show error snackbar with dismissible action
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error: ${state.message}',
            style: const TextStyle(color: DesignSystem.white),
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Dismiss',
            textColor: DesignSystem.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
    }

    // ───────────────────────────────────────────────────────────────────
    // STATE 4: Initial - Form reset (optional)
    // ───────────────────────────────────────────────────────────────────
    else if (state is TransactionInitial) {
      debugPrint('[FORM] TransactionInitial received, clearing form');
      _clearForm(); // Your existing clear logic
    }
  },
  
  // ═══════════════════════════════════════════════════════════════════════
  // CHILD: Your form UI goes here
  // ═══════════════════════════════════════════════════════════════════════
  child: SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(
      // Your form fields...
    ),
  ),
)
```

---

## Key State Mappings

| BLoC State | User Requirement | Action |
|-----------|-----------------|--------|
| `AIExtracting` | ExtractionLoading | Set `_isExtracting = true`, disable form |
| `AIExtracted` | ExtractionSuccess(data) | Populate all controllers, update `_selectedCurrency` |
| `TransactionError` | ExtractionError(message) | Show snackbar, set `_errorMessage` |
| `TransactionInitial` | Form reset | Clear all fields (optional) |

---

## Null Safety Handling

### For Nullable Quantity Field:
```dart
if (state.data.quantity != null) {
  _quantityController.text = state.data.quantity!.toStringAsFixed(2);
} else {
  _quantityController.text = '';
}
```

### For Nullable Unit Field:
```dart
if (state.data.unit != null && state.data.unit!.isNotEmpty) {
  _unitController.text = state.data.unit!;
} else {
  _unitController.text = '';
}
```

---

## Form Field Mappings

```dart
// StructuredDataDTO field → TextField controller
state.data.itemName           → _itemNameController
state.data.totalAmount        → _amountController
state.data.currency           → _selectedCurrency
state.data.advancePaid        → _advancePaidController
state.data.balanceDue         → _balanceDueController
state.data.quantity (nullable)→ _quantityController
state.data.unit (nullable)    → _unitController
```

---

## Progress Indicator UI

Show during `AIExtracting` state:

```dart
if (_isExtracting) ...[
  const LinearProgressIndicator(
    backgroundColor: Color(0xFFE8E8E8),
    valueColor: AlwaysStoppedAnimation<Color>(DesignSystem.emeraldGreen),
  ),
  const SizedBox(height: 12),
  const Text(
    'Extracting data from AI...',
    style: TextStyle(fontSize: 12, color: DesignSystem.textLight),
  ),
  const SizedBox(height: 20),
]
```

---

## Error Display UI

Show when `TransactionError` state is received:

```dart
if (_errorMessage != null)
  Container(
    padding: const EdgeInsets.all(12),
    margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(
      color: Colors.red.withOpacity(0.1),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.red, width: 1),
    ),
    child: Text(
      _errorMessage!,
      style: const TextStyle(color: Colors.red, fontSize: 14),
    ),
  ),
```

---

## Button Disabling During Loading

When `_isExtracting` is true, disable the Extract/Save buttons:

```dart
ElevatedButton(
  onPressed: !_isExtracting ? _saveTransaction : null,
  child: const Text('Save Transaction'),
)
```

---

## Debug Logging Points

The implementation logs at key points for debugging:

```
[FORM] BlocListener received state: AIExtracting
[FORM] Extraction in progress...
[FORM] Successfully extracted: Bananas
[FORM] Extraction error: Connection Refused...
[FORM] TransactionInitial received, clearing form
```

---

## User Flow

```
1. User enters raw context text
2. User clicks "Extract" button
   → ProcessExtractionEvent sent to BLoC
   → _isExtracting = true
   → Extract button disabled
   → LinearProgressIndicator shown

3. AI Service processes (5-15 seconds)
   → Ollama API call
   → Markdown cleaned
   → JSON parsed

4. AIExtracted state emitted
   → _populateFormFromExtraction() called
   → All fields populated with AI data
   → Extract button re-enabled
   → Success snackbar shown
   → _errorMessage cleared

5. User reviews data in form
   → Can edit any field manually
   → Currency can be adjusted

6. User clicks "Save" button
   → Validation occurs
   → SaveTransactionEvent emitted
   → (User must still provide PINs in EditScreen)
```

---

## Integration Checklist

- [ ] Import `TransactionBloc`, `TransactionState`, `TransactionEvent`
- [ ] Wrap form UI with `BlocListener<TransactionBloc, TransactionState>`
- [ ] Implement `listener:` callback with all 4 state handlers
- [ ] Initialize controllers in `initState()`
- [ ] Dispose controllers in `dispose()`
- [ ] Add `_errorMessage` and `_isExtracting` to state class
- [ ] Implement `_populateFormFromExtraction()` method
- [ ] Add progress indicator UI in builder
- [ ] Add error display UI in builder
- [ ] Test with real Ollama responses
- [ ] Verify null safety for optional fields

---

## Common Issues & Solutions

### Issue: Form not updating after extraction
**Solution**: Ensure `setState()` is called to trigger rebuild

### Issue: Null pointer on quantity/unit
**Solution**: Always check `!= null` before accessing

### Issue: SnackBar not showing
**Solution**: Check `if (mounted)` before showing

### Issue: Button stays disabled after error
**Solution**: Set `_isExtracting = false` in error handler

### Issue: Duplicate snackbars
**Solution**: Call `ScaffoldMessenger.of(context).hideCurrentSnackBar()` before showing new one

---

## State Transition Diagram

```
TransactionInitial
        ↓
    [User clicks Extract]
        ↓
    AIExtracting (loading, buttons disabled, progress shown)
        ↓
    [AI processes...]
        ↓
    ├─→ AIExtracted (success, form populated, buttons enabled)
    │
    └─→ TransactionError (error snackbar shown, buttons enabled)
        ↓
    [User clicks Save]
        ↓
    UpdatePendingTransactionEvent emitted
```
