# Keba Technical Audit

This document provides a technical state analysis of the "Keba" project, leading up to its planned pivot toward a "Relationship/Thread-centric" architecture.

## 1. Data Schema Analysis (Isar)
**Entities & Models:**
The database relies on Isar with two main mapped collections: `ShopModel` and `TransactionModel`.
- **Transaction Fields:** Stores financial tracking primitive data (`originalAmount`, `convertedAmountUsd`, `exchangeRateAtTime`, `status`). Real-world context is persisted via `rawContext`, `signatures`, and `proofAttachments`.
- **Embedded Structures:** Business nuances (e.g., `balanceDue`, `advancePaid`, `itemName`, `dueDate`) are serialized into an embedded `StructuredDataModel`.

**Isar Relationship Management:**
Currently, **Isar native relationships are not utilized.** Instead of using `@Backlink()` or `IsarLink<ShopModel>`, the architecture manually handles relationships via foreign keys (e.g., `late String shopId` defined within `TransactionModel` linking to `uuid` in a Shop). This flat approach lacks Isar’s automated cascading and lazy-loading capacities, meaning referential integrity must be manually enforced.

## 2. State Management Flow
**Architecture:**
The application strictly utilizes **flutter_bloc** mapped against event-driven logic (`Bloc<Event, State>`).

**Data State Propagation:**
- **In-Memory State Transitions:** Data interactions are governed by discrete Blocs (`TransactionBloc`, `ShopManagementBloc`). For example, `TransactionBloc` transitions from `TransactionInitial` → `AIExtracting` → `AIExtracted` (holding an active `_pendingExtraction` object in active memory) → `TransactionValidated`.
- **Reactive Database UI Updates:** When data is confirmed and committed to Isar, `IsarTransactionRepository.watchTransactions()` utilizes `.watch(fireImmediately: true)`. This creates a live `Stream<List<TransactionEntity>>` that automatically pushes UI changes directly to the Dashboard layout out-of-band of the standard bloc events, ensuring automatic re-renders.

## 3. Functional Scope
The app currently functions as a strict B2B Ledger. Functional paths include:
1. **Shop Provisioning:** Secure shop "Genesis" creation associating an Admin node via hashed PIN cryptography (`ShopManagementBloc: _onCreateShop`).
2. **Access Governance (Shiftovers & Invites):** Secure "Shift" transitions using double-PIN verification (incoming and outgoing admins).
3. **AI Generation:** Natural language string conversion to raw JSON arrays managed by `AiExtractionService`. Translates raw language to discrete variables on-the-fly (`ProcessRawInputEvent`).
4. **Transaction Validation & Calculations:** Enforced PIN signing for managers & customers. Calculates derived financial values (Balance due, Interests based on principal amount) directly inside the Bloc layer.

## 4. Architecture Bottlenecks
**Dependency Isolation (The ShopBloc / TransactionBloc Divide):**
The UI currently fails or acts unpredictably when no "Active Shop" is provided because **there is no cross-Bloc communication**. 
When the user submits a transaction via `TransactionBloc`'s `_onConfirmTransaction`, the entity's `shopId` is completely disconnected from the active state, aggressively hardcoded as:
```dart
shopId: 'ACTIVE_SHOP_ID', // Hardcoded!
```
The `TransactionBloc` is unaware of the `ShopManagementState`. It cannot confirm if the active session is legitimate. This siloed dependency creates ghost validations and data isolation. 

## 5. Offline Readiness
**Strengths:**
- The architecture correctly conforms to local-first persistence protocols using the Isar SDK. All final states (saveShop, saveTransaction) are executed strictly offline.
- Subscribing to Stream watches directly from Isar handles reactive data representation gracefully with or without internet.

**Weaknesses:**
- The AI Extraction (`ProcessRawInputEvent` calling `AiExtractionService`) lacks an explicit offline fallback. If connection drops mid-process, the bloc throws an `AiParsingException` and blindly resets state to `TransactionInitial` after 2 seconds, losing all user context unexpectedly. 

## 6. Constraints & "Moto G" Device Risks
**The Late Initialization Crash Threat:**
The models (`TransactionModel` & `ShopModel`) extensively rely on the `late` keyword modifiers.
```dart
@Index()
late String shopId;
late double originalAmount;
late String originalCurrency;
late String rawContext;
@enumerated
late TransactionStatusModel status;
```
If a mobile device with heavily constrained RAM (like the Moto G Play) truncates the parsing process, or if an edge-case extraction yields incomplete object references during Dart mapping (`TransactionModel.fromDomain`), interacting with an uninitialized `late` variable will instantly surface a `LateInitializationError` crashing the application violently without safe recovery.

**Source of Truth Fragility:**
While Isar is the final layer, the **functional source of truth is highly un-synchronized in memory.** 
The `_pendingExtraction` property living inside `TransactionBloc` acts as a crucial interim memory store. If the Android system reclaims the Bloc layer during a background shift (WhatsApp-style UX), the `_pendingExtraction` resets to null. Any ongoing interaction/modification is wiped permanently.
