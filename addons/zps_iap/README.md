# IapManager template

Drop-in GDScript wrapper cho Google Play Billing qua `zps_iap` plugin.

## Cài đặt

**Copy** `iap_manager.gd` vào project game: `res://addons/iap/iap_manager.gd`

Xong. Không cần autoload, không cần cấu hình project.godot.

## Flow chuẩn (lazy-buy)

```
Scene mở (e.g., Shop) _ready
  ↓
var iap = IapManager.new()
add_child(iap)
iap.init_iap([...])         → plugin connect signal (KHÔNG auto-query)
  ↓
iap.query_products()         → khi UI shop cần show prices
  ↓
signal products_ready(ids)   → render pack UI với get_local_price(id)
  ↓
user click Buy
  ↓
iap.buy(id)
  • cache HIT → Google Play UI show luôn
  • cache MISS → tự query + retry buy (user thấy loading ngắn)
  ↓
signal purchased(p)          → backend verify + grant
  ↓
iap.consume(p.purchase_token)
  ↓
signal consumed(token)       → pack có thể mua lại
```

## Use case tối thiểu

```gdscript
extends Control

const PACKS := ["zps.pack1", "zps.pack2", "zps.pack3"]

var iap: IapManager

func _ready():
    iap = IapManager.new()
    add_child(iap)
    if not iap.init_iap(PACKS):
        $BuyButton.visible = false   # editor/desktop → ẩn nút Nạp
        return
    iap.products_ready.connect(_on_products_ready)
    iap.purchased.connect(_on_purchased)
    iap.purchase_failed.connect(_on_purchase_failed)
    iap.consumed.connect(_on_consumed)

    iap.query_products()  # chủ động load prices cho UI

func _on_products_ready(ids: Array):
    for pid in ids:
        print("%s — %s" % [iap.get_title(pid), iap.get_local_price(pid)])

func _on_buy_pressed():
    iap.buy("zps.pack1")  # cache miss → tự query + retry, không cần game lo

func _on_purchased(p: Dictionary):
    Backend.verify_and_grant(p, func(ok):
        if ok:
            iap.consume(p.purchase_token))

func _on_purchase_failed(code: int, msg: String):
    $Toast.show("Mua thất bại: " + msg)

func _on_consumed(token: String):
    pass
```

## API (tương đương cocos IAP)

### Per-product getters

| Cocos cũ | IapManager | Trả về |
|---|---|---|
| `getLocalPrice(id)` | `iap.get_local_price(id)` | `"99,000 ₫"` |
| `getPriceAmount(id)` | `iap.get_price_amount(id)` | `99000.0` |
| — | `iap.get_price_amount_micros(id)` | `99000000000` |
| `getCurrencyCode(id)` | `iap.get_currency(id)` | `"VND"` |
| `getTitle(id)` | `iap.get_title(id)` | `"Pack 1"` |
| `getDescription(id)` | `iap.get_description(id)` | `"Best value"` |
| `isProductAvailable(id)` | `iap.is_product_ready(id)` | `true/false` |

### Bundle getters (convenience)

| Method | Return | Dùng khi |
|---|---|---|
| `iap.get_product_info(id)` | `Dictionary` | Shop UI render 1 pack — thay vì gọi 6 getter |
| `iap.get_products_info()` | `Array[Dictionary]` | Dump toàn bộ cached packs xuống UI |
| `iap.get_all_prices()` | `Dictionary` `{id: price_str}` | Build price map cho lookup nhanh |
| `iap.get_registered_product_ids()` | `Array[String]` | List IDs đã register (bất kể cache) |
| `iap.get_ready_product_ids()` | `Array[String]` | Chỉ IDs đã cache (filter loading) |

`get_product_info(id)` trả về Dictionary với keys:
```
{
    "product_id": "zps.pack1",
    "price": "99,000 ₫",
    "amount": 99000.0,
    "amount_micros": 99000000000,
    "currency": "VND",
    "title": "Pack 1",
    "description": "Best value",
    "cached": true,
}
```

### Action API

| Cocos cũ | IapManager |
|---|---|
| `buy(id)` | `iap.buy(id)` (lazy-query built-in) |
| `consume(token)` | `iap.consume(token)` |
| `acknowledge(token)` | `iap.acknowledge(token)` |
| `queryPurchases()` | `iap.query_purchases()` |
| listener mua ok / pending init | signal `purchased` |

### Escape hatch

`iap.get_raw_plugin()` → Object — truy cập plugin singleton trực tiếp khi cần
method chưa wrap (vd `purchase_with_offer`, `update_subscription`).

## Signals

| Signal | Args |
|---|---|
| `products_ready` | `Array[String]` — product IDs Google Play xác nhận |
| `products_failed` | `code: int`, `message: String`, `product_ids: Array` |
| `purchased` | `Dictionary` — `product_id`, `purchase_token`, `order_id`, `purchase_time`, `purchase_state`, `is_acknowledged`, `is_auto_renewing`, `quantity`, `signature`, `original_json` |
| `purchase_failed` | `code: int`, `message: String` |
| `consumed` | `purchase_token: String` |
| `consume_failed` | `code: int`, `message: String`, `purchase_token: String` |
| `acknowledged` | `purchase_token: String` |
| `acknowledge_failed` | `code: int`, `message: String`, `purchase_token: String` |
| `plugin_connected` / `plugin_disconnected` / `plugin_connect_error` | billing client low-level (debug) |

## Lưu ý quan trọng

- **`init_iap()` KHÔNG tự query** — tránh timing bug (billing callback fire trước khi scene tree fully settled). Game gọi `query_products()` khi UI shop cần price.
- **`buy()` có lazy-query built-in** — cache miss thì wrapper tự query + retry, game không cần xử lý.
- **`init_iap()` return `false` trên editor/desktop** — plugin chỉ có Android build. Game dùng return value để ẩn nút "Nạp".
- **`purchased` fire nhiều lần** trong 1 session: init restore (nếu có pending), buy mới. Handler phải idempotent.
- **Consumable vs Non-consumable**:
  - Consumable (gold pack) → `consume(token)` → mua lại được.
  - Non-consumable (remove ads) → `acknowledge(token)` → không re-buy.
- **Obfuscated account ID** (khuyến nghị nếu có backend verify):
  ```gdscript
  iap.set_user_ids(user_id)
  iap.buy("zps.pack1")
  ```
- **KHÔNG add IapManager vào project.godot autoload** — sẽ lock script vào game PCK, mất CDN updateability.

## CDN update (không cần rebuild game PCK)

Template hoạt động liền mạch với pipeline `cocos_bootstrap` + shared-godot-patch:

```
APK ship v1 của iap_manager.gd ở addons/iap/
   ↓
Game start:
   CocosBootstrap autoload (order 1) → _init():
      load_resource_pack(shared.pck, replace_files=true)
      → addons/iap/iap_manager.gd giờ trỏ shared.pck
   ↓
Main scene, Shop scene, etc. load sau → preload/new() → thấy version mới ✓
   ↓
Update sau này:
   1. Team IAP sửa addons/iap/iap_manager.gd trong repo shared-godot-patch
   2. CI build shared.pck → CDN
   3. Client pull shared.pck (~vài MB, không phải full.pck)
   4. Lần mở game tiếp theo → IapManager.new() dùng code mới
```

**Miễn là game KHÔNG register IapManager làm autoload trong project.godot**, mọi scene load script ở thời điểm bất kỳ sau bootstrap đều thấy version mới.

## Tùy biến

`iap_manager.gd` là source code của Anh — copy xong tự do sửa.

### Đổi `class_name`

```diff
- class_name IapManager
+ class_name MyGameIap
```

Rồi Find/Replace `IapManager` → `MyGameIap` trong game code.

### Đổi tên signal (vd thêm prefix `iap_`)

```diff
- signal products_ready(available_product_ids: Array)
+ signal iap_products_ready(available_product_ids: Array)
```

Rồi rename `emit` trong body. IDE Find/Replace 8 signal × 2 chỗ (declare + emit) = ~16 thay đổi.

### Đổi plugin singleton name (nếu team publish plugin tên khác)

```diff
- const PLUGIN_NAME := "zps_iap"
+ const PLUGIN_NAME := "my_iap"
```

### Thêm business logic custom

```gdscript
func buy(product_id: String) -> Dictionary:
    Analytics.log("iap_buy_start", {"product": product_id})
    return super.buy(product_id)  # không có super cho non-inherited — inline logic
```

### Cảnh báo khi edit

- Dùng CDN update: file edit **phải ship qua shared.pck** — nếu không update CDN sẽ override lại bằng version gốc trong shared.pck.
- Đơn giản hơn: mỗi game có copy riêng của `iap_manager.gd`, không share qua shared.pck.
- Update native plugin code (Kotlin) vẫn CDN-able qua plugin AAR rebuild.

## Tại sao không auto-query trong init_iap()?

Phiên bản trước của template auto gọi `query_product_details` ngay trong `init_iap()` nếu `_iap.is_ready()` — flow bị **stuck**: BillingClient callback không fire, cache rỗng, buy reject.

Giả thuyết (verified bằng revert test trên godot-showcase): khi `init_iap()` chạy ngay trong `_ready()`, Godot plugin v2 bridge hoặc scene tree lifecycle chưa ổn định → billing callback bị drop.

**Fix**: delay query sang user interaction (button press). Hoặc để `buy()` lazy-query + retry tự động. Đây là pattern `iap_check.gd` showcase đã verify.
