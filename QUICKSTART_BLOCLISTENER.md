# TransactionForm BlocListener - Quick Start Guide

## 📋 What You Asked For

You needed a `BlocListener<TransactionBloc, TransactionState>` that:

✅ Handles **AIExtracting** state → disables "Extract" button, shows LinearProgressIndicator  
✅ Handles **AIExtracted** state → maps StructuredDataDTO fields to TextEditingControllers  
✅ Handles **TransactionError** state → shows SnackBar with error message  
✅ Handles **null safety** for optional fields (quantity, unit)  
✅ Keeps code clean, modular, and follows Flutter best practices  

---

## 🎯 What You Got

### Option 1: Complete Form (Recommended for new screens)
**File**: [`lib/presentation/screens/transaction_form.dart`](transaction_form.dart)

A production-ready TransactionForm that includes:
- Complete BlocListener implementation
- All UI components (fields, buttons, progress indicator)
- Error display container
- State management helpers

**Use this if**: You're building a new dedicated transaction entry screen.

---

### Option 2: BlocListener Reference (For existing forms)
**File**: [`BLOCLISTENER_REFERENCE.md`](BLOCLISTENER_REFERENCE.md)

A detailed code snippet and documentation showing:
- The exact BlocListener code you can copy/paste
- State-by-state handler explanations
- Null safety patterns
- Common issues & solutions

**Use this if**: You have an existing form and just need the BlocListener portion.

---

## 🚀 The Core BlocListener Code

Here's the essence of what you need:

```dart
BlocListener<TransactionBloc, TransactionState>(
  listener: (context, state) {
    
    // STATE 1: Loading
    if (state is AIExtracting) {
      setState(() {
        _isExtracting = true;
        _errorMessage = null;
      });
    }
    
    // STATE 2: Success - Populate form
    else if (state is AIExtracted) {
      _itemNameController.text = state.data.itemName;
      _amountController.text = state.data.totalAmount.toStringAsFixed(2);
      _advancePaidController.text = state.data.advancePaid.toStringAsFixed(2);
      _balanceDueController.text = state.data.balanceDue.toStringAsFixed(2);
      
      // Handle nullable quantity
      if (state.data.quantity != null) {
        _quantityController.text = state.data.quantity!.toStringAsFixed(2);
      }
      
      // Handle nullable unit
      if (state.data.unit != null && state.data.unit!.isNotEmpty) {
        _unitController.text = state.data.unit!;
      }
      
      setState(() {
        _selectedCurrency = state.data.currency.toUpperCase();
        _errorMessage = null;
        _isExtracting = false;
      });
      
      _showSuccessSnackBar('Extraction complete: ${state.data.itemName}');
    }
    
    // STATE 3: Error
    else if (state is TransactionError) {
      setState(() {
        _isExtracting = false;
        _errorMessage = state.message;
      });
      
      _showErrorSnackBar('Error: ${state.message}');
    }
    
    // STATE 4: Initial (optional reset)
    else if (state is TransactionInitial) {
      _clearForm();
    }
  },
  child: YourFormUI(),
)
```

---

## 🔧 Integration Steps

### Step 1: Set up your StatefulWidget
```dart
class MyTransactionForm extends StatefulWidget {
  @override
  State<MyTransactionForm> createState() => _MyTransactionFormState();
}

class _MyTransactionFormState extends State<MyTransactionForm> {
  // Controllers
  late TextEditingController _itemNameController;
  late TextEditingController _amountController;
  late TextEditingController _quantityController;
  late TextEditingController _unitController;
  late TextEditingController _advancePaidController;
  late TextEditingController _balanceDueController;
  
  // Local state
  String _selectedCurrency = 'CDF';
  String? _errorMessage;
  bool _isExtracting = false;
  
  @override
  void initState() {
    super.initState();
    _itemNameController = TextEditingController();
    _amountController = TextEditingController();
    _quantityController = TextEditingController();
    _unitController = TextEditingController();
    _advancePaidController = TextEditingController();
    _balanceDueController = TextEditingController();
  }
```

### Step 2: Implement helper methods
```dart
void _populateFormFromExtraction(StructuredDataDTO data) {
  _itemNameController.text = data.itemName;
  _amountController.text = data.totalAmount.toStringAsFixed(2);
  
  if (data.quantity != null) {
    _quantityController.text = data.quantity!.toStringAsFixed(2);
  }
  
  if (data.unit != null && data.unit!.isNotEmpty) {
    _unitController.text = data.unit!;
  }
  
  setState(() {
    _selectedCurrency = data.currency.toUpperCase();
    _errorMessage = null;
    _isExtracting = false;
  });
}

void _clearForm() {
  _itemNameController.clear();
  _amountController.clear();
  _quantityController.clear();
  _unitController.clear();
  _advancePaidController.clear();
  _balanceDueController.clear();
  setState(() {
    _selectedCurrency = 'CDF';
    _errorMessage = null;
  });
}
```

### Step 3: Wrap your form in BlocListener
```dart
@override
Widget build(BuildContext context) {
  return BlocListener<TransactionBloc, TransactionState>(
    listener: (context, state) {
      if (state is AIExtracting) {
        setState(() => _isExtracting = true);
      } else if (state is AIExtracted) {
        _populateFormFromExtraction(state.data);
      } else if (state is TransactionError) {
        setState(() => _errorMessage = state.message);
        _showErrorSnackBar(state.message);
      }
    },
    child: YourFormUI(),
  );
}
```

### Step 4: Show progress & errors in UI
```dart
// In your form builder:

// Progress indicator
if (_isExtracting)
  LinearProgressIndicator(
    valueColor: AlwaysStoppedAnimation(DesignSystem.emeraldGreen),
  ),

// Error message
if (_errorMessage != null)
  Text('Error: $_errorMessage', style: TextStyle(color: Colors.red)),

// Disable button during loading
ElevatedButton(
  onPressed: !_isExtracting ? _saveTransaction : null,
  child: Text('Save'),
)
```

### Step 5: Dispose controllers
```dart
@override
void dispose() {
  _itemNameController.dispose();
  _amountController.dispose();
  _quantityController.dispose();
  _unitController.dispose();
  _advancePaidController.dispose();
  _balanceDueController.dispose();
  super.dispose();
}
```

---

## ✅ Field Mapping Reference

| StructuredDataDTO | Your Controller | Nullable? |
|------------------|-----------------|-----------|
| `itemName` | `_itemNameController` | ❌ No |
| `totalAmount` | `_amountController` | ❌ No |
| `currency` | `_selectedCurrency` | ❌ No |
| `advancePaid` | `_advancePaidController` | ❌ No |
| `balanceDue` | `_balanceDueController` | ❌ No |
| `quantity` | `_quantityController` | ✅ Yes (check != null) |
| `unit` | `_unitController` | ✅ Yes (check != null) |

---

## 🎨 UI States You'll Show

### State: AIExtracting
```
┌─────────────────────────────┐
│ [==================] 60%    │  ← LinearProgressIndicator
│ Extracting data from AI...  │
│                             │
│ Item Name: ________________ │
│ Amount:    ________________ │
│ Currency:  [CDF ▼]         │
│                             │
│ [Clear]           [Save ⊘] │  ← Button disabled
└─────────────────────────────┘
```

### State: AIExtracted
```
┌─────────────────────────────┐
│ ✓ Extraction complete      │  ← Success snackbar
│                             │
│ Item Name: Bananas         │  ← Populated
│ Amount:    5000.00         │  ← Populated
│ Currency:  CDF ▼           │  ← Updated
│ Quantity:  5               │  ← Populated (if provided)
│ Unit:      Bunch           │  ← Populated (if provided)
│                             │
│ [Clear]           [Save] ✓ │  ← Button enabled
└─────────────────────────────┘
```

### State: TransactionError
```
┌─────────────────────────────┐
│ ⚠ Error: Connection Refused│  ← Error snackbar
│                             │
│ ┌───────────────────────┐   │
│ │ ❌ Connection Refused:   │  ← Error container
│ │ Unable to reach local │  │
│ │ LLM server...        │  │
│ └───────────────────────┘   │
│                             │
│ Item Name: ________________ │
│ Amount:    ________________ │
│                             │
│ [Clear]           [Save] ✓ │  ← Button re-enabled
└─────────────────────────────┘
```

---

## 🐛 Debugging Checklist

- [ ] BlocListener receives AIExtracting state → check debug logs
- [ ] Form fields are populated → verify controller.text is set
- [ ] Nullable fields handled correctly → test with empty quantity/unit
- [ ] Progress indicator shows → verify _isExtracting = true
- [ ] Error snackbar displays → trigger connection error
- [ ] Button is disabled during loading → check onPressed: !_isExtracting
- [ ] Form clears on TransactionInitial → optional but good to test

---

## 🎓 Key Concepts

**State Pattern**: Different states (Extracting, Extracted, Error) trigger different UI updates.

**Null Safety**: Always check `!= null` before using nullable fields from StructuredDataDTO.

**SetState**: Use `setState()` to rebuild UI when local variables change.

**Mounted Check**: Use `if (mounted)` before showing dialogs/snackbars to avoid errors.

**Separation of Concerns**: BLoC manages business logic, Form manages UI state.

---

## 📚 Files to Reference

1. **Complete Example**: [`transaction_form.dart`](../presentation/screens/transaction_form.dart)
2. **Detailed Reference**: [`BLOCLISTENER_REFERENCE.md`](./BLOCLISTENER_REFERENCE.md)
3. **BLoC States**: [`transaction_state.dart`](../presentation/blocs/transaction_state.dart)
4. **DTO Structure**: [`ai_extraction_service.dart`](../data/services/ai_extraction_service.dart)

---

## ❓ FAQ

**Q: Can I use this in my existing form?**  
A: Yes! Use the code from `BLOCLISTENER_REFERENCE.md` as a template.

**Q: What if a field from StructuredDataDTO is null?**  
A: Always check `!= null` and `!isEmpty` before setting controller.text.

**Q: Do I need to emit SaveTransactionEvent here?**  
A: No! The BLocListener only populates the form. User clicks "Save" to emit that event.

**Q: Can I edit fields after extraction?**  
A: Yes! Fields are enabled after extraction. Changes aren't sent to BLoC until user clicks Save.

**Q: What about the exchange rate and converted USD?**  
A: Those are in `AIExtracted` state but typically shown in EditTransactionScreen, not the entry form.

---

## 🚢 Production Checklist

- [ ] Null safety verified for quantity and unit
- [ ] Error messages are user-friendly
- [ ] Progress indicator looks good
- [ ] Snackbars don't overlap
- [ ] Controller cleanup in dispose()
- [ ] No memory leaks (use `if (mounted)`)
- [ ] Test with slow network (Ollama delay)
- [ ] Test with Ollama offline
- [ ] Test with all optional fields empty
- [ ] Test with all fields populated

---

**You're all set!** Copy the code, adapt to your needs, and you'll have a clean BLoC-integrated form. 🎉
