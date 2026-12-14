"""
RetailIQ - Realistic Synthetic Indian E-Commerce Dataset Generator
Generates 3 complete years (2023-01-01 to 2025-12-31) of internally consistent,
reconciled retail data in CSV format and MySQL-compatible SQL seed format.

Fixed seed = 42 for 100% reproducibility.
"""

import csv
import os
import random
from datetime import date, datetime, timedelta
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path
from faker import Faker

SEED = 42
random.seed(SEED)
fake = Faker("en_IN")
Faker.seed(SEED)

BASE_DIR = Path(__file__).resolve().parent.parent
DATASETS_DIR = BASE_DIR / "datasets"
SQL_SEED_PATH = BASE_DIR / "database" / "05_insert_data.sql"

START_DATE = date(2023, 1, 1)
END_DATE = date(2025, 12, 31)

# 10 Indian cities with accurate states
CITIES = [
    ("Hyderabad", "Telangana", 0.16),
    ("Bengaluru", "Karnataka", 0.16),
    ("Mumbai", "Maharashtra", 0.15),
    ("Delhi", "Delhi", 0.13),
    ("Chennai", "Tamil Nadu", 0.11),
    ("Pune", "Maharashtra", 0.09),
    ("Kolkata", "West Bengal", 0.07),
    ("Ahmedabad", "Gujarat", 0.05),
    ("Visakhapatnam", "Andhra Pradesh", 0.04),
    ("Vijayawada", "Andhra Pradesh", 0.04),
]

CATEGORIES = [
    ("Electronics", "Smartphones, laptops, audio devices, smartwatches, and consumer tech."),
    ("Clothing", "Men's, women's, and kids' ethnic and western apparel."),
    ("Footwear", "Running shoes, formal shoes, sandals, and casual sneakers."),
    ("Books", "Academic textbooks, competitive exam guides, fiction, and business books."),
    ("Furniture", "Ergonomic office chairs, study tables, wardrobes, and living room furniture."),
    ("Home Appliances", "Air purifiers, vacuum cleaners, ceiling fans, and water purifiers."),
    ("Beauty and Personal Care", "Skincare, haircare, grooming kits, and cosmetics."),
    ("Sports", "Cricket gear, badminton rackets, yoga mats, and fitness equipment."),
    ("Groceries", "Organic staples, dry fruits, spices, coffee, and pantry essentials."),
    ("Mobile Accessories", "Fast chargers, tempered glass, phone cases, and power banks."),
    ("Kitchen Appliances", "Mixer grinders, air fryers, induction cooktops, and electric kettles."),
    ("Toys", "Educational STEM kits, board games, action figures, and puzzles."),
    ("Stationery", "Notebooks, fountain pens, desk organizers, and art supplies."),
    ("Automotive Accessories", "Car dashcams, tyre inflators, seat covers, and helmet gear."),
    ("Health and Wellness", "Protein supplements, BP monitors, glucometers, and multivitamins."),
]

# Category price ranges (min_cost, max_cost), margin range, return propensity, demand weight
CATEGORY_PROFILES = {
    "Electronics": (2500, 42000, 0.14, 0.30, 0.09, 1.1),
    "Clothing": (320, 2600, 0.35, 0.55, 0.14, 1.5),
    "Footwear": (450, 3800, 0.30, 0.50, 0.12, 1.1),
    "Books": (120, 850, 0.28, 0.45, 0.03, 1.2),
    "Furniture": (2200, 24000, 0.20, 0.38, 0.05, 0.5),
    "Home Appliances": (1200, 18000, 0.18, 0.34, 0.06, 0.7),
    "Beauty and Personal Care": (140, 1800, 0.38, 0.60, 0.05, 1.3),
    "Sports": (280, 5500, 0.25, 0.45, 0.06, 0.8),
    "Groceries": (80, 950, 0.18, 0.32, 0.02, 1.6),
    "Mobile Accessories": (150, 2200, 0.35, 0.58, 0.06, 1.4),
    "Kitchen Appliances": (650, 9500, 0.22, 0.38, 0.06, 0.9),
    "Toys": (180, 2400, 0.30, 0.50, 0.04, 0.8),
    "Stationery": (60, 650, 0.32, 0.52, 0.02, 1.2),
    "Automotive Accessories": (250, 4800, 0.25, 0.42, 0.05, 0.7),
    "Health and Wellness": (220, 3400, 0.30, 0.50, 0.04, 1.0),
}

PRODUCT_NOUNS = {
    "Electronics": ["Pro Smartphone", "Bluetooth ANC Headphones", "4K Smart Monitor", "AMOLED Smartwatch", "Wireless Earbuds", "Ultrabook Laptop", "Portable SSD 1TB", "Tablet 11-inch"],
    "Clothing": ["Cotton Kurta Set", "Slim Fit Denim Jeans", "Linen Casual Shirt", "Festive Silk Saree", "Hooded Sweatshirt", "Formal Blazer", "Polo T-Shirt", "Chino Trousers"],
    "Footwear": ["Mesh Running Shoes", "Leather Derby Shoes", "Memory Foam Sneakers", "Trekking Sandals", "Canvas Loafers", "Badminton Court Shoes", "Ethnic Jutti", "Slip-On Clogs"],
    "Books": ["SQL Mastery Guide", "Data Engineering Handbook", "Indian Polity Edition", "Modern Fiction Novel", "Quantitative Aptitude", "System Design Primer", "Clean Architecture", "Financial Freedom"],
    "Furniture": ["Ergonomic Mesh Chair", "Engineered Wood Desk", "3-Door Wardrobe", "Bookshelf 5-Tier", "Orthopedic Mattress", "Coffee Table Oak", "TV Console Unit", "Foldable Study Table"],
    "Home Appliances": ["HEPA Air Purifier", "Robotic Vacuum Cleaner", "BLDC Ceiling Fan", "RO+UV Water Purifier", "Steam Iron Press", "Oil-Filled Room Heater", "Tower Air Cooler", "Dehumidifier Pro"],
    "Beauty and Personal Care": ["Vitamin C Serum", "Herbal Hair Oil", "Beard Trimmer Pro", "Sunscreen SPF 50", "Matte Lipstick Set", "Charcoal Face Wash", "Keratin Shampoo", "Aloe Moisturizer"],
    "Sports": ["Kashmir Willow Bat", "Carbon Badminton Racket", "Anti-Slip Yoga Mat", "Adjustable Dumbbell Set", "Football Size 5", "Skipping Rope Speed", "Tennis Racket Pro", "Resistance Bands Set"],
    "Groceries": ["Kashmiri Almonds 500g", "Cold Pressed Mustard Oil", "Filter Coffee Powder", "Organic Toor Dal 2kg", "Basmati Rice Classic 5kg", "Darjeeling Green Tea", "Raw Forest Honey", "Garam Masala Blend"],
    "Mobile Accessories": ["65W GaN Fast Charger", "20000mAh Power Bank", "MagSafe Silicone Case", "Braided USB-C Cable", "Tempered Glass Guard", "Car Phone Mount", "Laptop Stand Aluminum", "USB-C Multiport Hub"],
    "Kitchen Appliances": ["750W Mixer Grinder", "Digital Air Fryer 4L", "2000W Induction Cooktop", "Stainless Electric Kettle", "Sandwich Grill Maker", "Hand Blender 300W", "Rice Cooker 1.8L", "Cold Press Juicer"],
    "Toys": ["STEM Robotics Kit", "Wooden Chess Board", "Magnetic Building Tiles", "Die-Cast Racing Car", "1000-Piece Puzzle", "Strategy Board Game", "Plush Teddy Bear", "Kids Art Easel"],
    "Stationery": ["Hardbound Dot Journal", "Fountain Pen Brass", "Acrylic Desk Organizer", "Watercolor Brush Set", "A4 Copier Ream", "Scientific Calculator", "Gel Pen Pack of 12", "Magnetic Whiteboard"],
    "Automotive Accessories": ["Full HD Car Dashcam", "Digital Tyre Inflator", "Full-Face Helmet", "Microfiber Cleaning Kit", "Leatherette Seat Cover", "Vacuum Car Cleaner", "LED Headlight Bulbs", "Blind Spot Mirror"],
    "Health and Wellness": ["Whey Protein Isolate 1kg", "Digital BP Monitor", "Pulse Oximeter", "Multivitamin 60 Tabs", "Omega-3 Fish Oil", "Heating Pad Electric", "Glucometer Test Kit", "Ashwagandha Capsules"],
}

ADJECTIVES = ["Aura", "Veda", "Zenith", "Kisan", "Metro", "Bharat", "Prime", "Apex", "Nova", "Surya", "Indus", "Crest", "Pulse", "Swift", "Vibe"]

RETURN_REASONS = [
    ("Defective Product", 0.22),
    ("Size/Fit Issue", 0.24),
    ("Quality Not as Expected", 0.20),
    ("Damaged in Transit", 0.14),
    ("Wrong Item Delivered", 0.09),
    ("Changed Mind", 0.07),
    ("Late Delivery", 0.04),
]

PAYMENT_METHODS = [
    ("UPI", 0.42),
    ("Credit Card", 0.20),
    ("Debit Card", 0.15),
    ("Cash on Delivery", 0.12),
    ("Wallet", 0.06),
    ("Net Banking", 0.05),
]


def d2(val) -> Decimal:
    return Decimal(str(val)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def weighted_choice(options_with_weights):
    items = [o[0] for o in options_with_weights]
    weights = [o[1] for o in options_with_weights]
    return random.choices(items, weights=weights, k=1)[0]


def pick_city():
    cities = [(c, s) for c, s, _ in CITIES]
    weights = [w for _, _, w in CITIES]
    return random.choices(cities, weights=weights, k=1)[0]


def sql_escape(val):
    if val is None:
        return "NULL"
    if isinstance(val, (int, Decimal)):
        return str(val)
    if isinstance(val, float):
        return f"{val:.2f}"
    if isinstance(val, (date, datetime)):
        return f"'{val}'"
    s = str(val).replace("\\", "\\\\").replace("'", "''")
    return f"'{s}'"


def generate_customers(n=1000):
    customers = []
    used_emails = set()
    used_phones = set()
    genders = ["Male", "Female", "Other", "Prefer not to say"]
    gender_weights = [0.51, 0.45, 0.02, 0.02]

    for cid in range(1, n + 1):
        gender = random.choices(genders, weights=gender_weights, k=1)[0]
        first = fake.first_name_male() if gender == "Male" else (fake.first_name_female() if gender == "Female" else fake.first_name())
        last = fake.last_name()

        # Unique email
        base_local = f"{first}.{last}".lower().replace(" ", "")
        base_local = "".join(ch for ch in base_local if ch.isalnum() or ch == ".")
        domain = random.choice(["gmail.com", "yahoo.co.in", "outlook.com", "rediffmail.com", "icloud.com"])
        email = f"{base_local}{cid}@{domain}"
        while email in used_emails:
            email = f"{base_local}{cid}_{random.randint(10,99)}@{domain}"
        used_emails.add(email)

        # Unique Indian mobile phone
        while True:
            prefix = random.choice(["9", "8", "7", "6"])
            phone = f"+91-{prefix}{random.randint(100000000, 999999999)}"
            if phone not in used_phones:
                used_phones.add(phone)
                break

        dob = fake.date_of_birth(minimum_age=19, maximum_age=64)
        # Registration dates spread from mid-2022 through late-2025
        min_reg = max(date(2022, 6, 1), date(dob.year + 18, dob.month, min(dob.day, 28)))
        # Ensure ~60% registered before 2024-01-01 so cohorts span 3 years
        if cid <= 380:
            reg_start, reg_end = date(2022, 6, 1), date(2023, 6, 30)
        elif cid <= 720:
            reg_start, reg_end = date(2023, 7, 1), date(2024, 12, 31)
        else:
            reg_start, reg_end = date(2025, 1, 1), date(2025, 11, 25)
        reg_start = max(reg_start, min_reg)
        reg_date = reg_start + timedelta(days=random.randint(0, max(0, (reg_end - reg_start).days)))

        city, state = pick_city()
        created_at = datetime.combine(reg_date, datetime.min.time()) + timedelta(
            hours=random.randint(8, 22), minutes=random.randint(0, 59), seconds=random.randint(0, 59)
        )
        customers.append({
            "customer_id": cid,
            "first_name": first,
            "last_name": last,
            "email": email,
            "phone": phone,
            "gender": gender,
            "date_of_birth": dob,
            "city": city,
            "state": state,
            "country": "India",
            "registration_date": reg_date,
            "created_at": created_at,
        })
    return customers


def generate_categories():
    return [
        {"category_id": idx, "category_name": name, "description": desc}
        for idx, (name, desc) in enumerate(CATEGORIES, start=1)
    ]


def generate_suppliers(n=50):
    suppliers = []
    used_names = set()
    used_emails = set()
    suffixes = ["Enterprises", "Distributors", "Traders", "Retail Pvt Ltd", "Exports", "Industries", "Supply Co", "Commerce"]
    for sid in range(1, n + 1):
        city, state = pick_city()
        while True:
            sname = f"{fake.last_name()} {random.choice(ADJECTIVES)} {random.choice(suffixes)}"
            if sname not in used_names:
                used_names.add(sname)
                break
        contact = fake.name()
        slug = "".join(ch for ch in sname.lower() if ch.isalnum())[:16]
        email = f"sales@{slug}{sid}.in"
        while email in used_emails:
            email = f"sales@{slug}{sid}x.in"
        used_emails.add(email)
        phone = f"+91-{random.choice(['9','8','7'])}{random.randint(100000000, 999999999)}"
        suppliers.append({
            "supplier_id": sid,
            "supplier_name": sname,
            "contact_person": contact,
            "email": email,
            "phone": phone,
            "city": city,
            "state": state,
            "country": "India",
        })
    return suppliers


def generate_products(categories, suppliers, n=500):
    products = []
    # Guarantee every category gets at least 25 products (15 * 33 = 495 + 5)
    cat_ids = []
    for c in categories:
        cat_ids.extend([c["category_id"]] * 33)
    while len(cat_ids) < n:
        cat_ids.append(random.randint(1, len(categories)))
    random.shuffle(cat_ids)

    # Mark 25 products as never-sold, 15 as clearance/loss-making
    never_sold_pids = set(random.sample(range(1, n + 1), 25))
    remaining_pids = [p for p in range(1, n + 1) if p not in never_sold_pids]
    loss_maker_pids = set(random.sample(remaining_pids, 14))

    for pid in range(1, n + 1):
        cat_id = cat_ids[pid - 1]
        cat_name = categories[cat_id - 1]["category_name"]
        min_c, max_c, min_m, max_m, _, _ = CATEGORY_PROFILES[cat_name]

        noun = random.choice(PRODUCT_NOUNS[cat_name])
        adj = random.choice(ADJECTIVES)
        variant = random.choice(["Classic", "Plus", "Max", "Lite", "Edition", "Series", "V2", "Pro"])
        pname = f"{adj} {noun} {variant} #{pid:03d}"
        sku = f"RIQ-{cat_name[:3].upper()}-{pid:04d}"
        sup_id = random.randint(1, len(suppliers))

        cost_price = d2(random.uniform(min_c, max_c))
        if pid in loss_maker_pids:
            # Clearance / loss-leader product priced below or barely above cost
            selling_price = d2(float(cost_price) * random.uniform(0.78, 0.96))
            if selling_price <= Decimal("10.00"):
                selling_price = Decimal("49.00")
        else:
            margin = random.uniform(min_m, max_m)
            selling_price = d2(float(cost_price) * (1.0 + margin))

        if pid in never_sold_pids and random.random() < 0.35:
            status = random.choice(["Inactive", "Discontinued"])
        else:
            status = random.choices(["Active", "Inactive", "Discontinued"], weights=[0.92, 0.05, 0.03], k=1)[0]

        created_at = datetime(2022, random.randint(6, 12), random.randint(1, 28), random.randint(9, 18), 0, 0)
        products.append({
            "product_id": pid,
            "product_name": pname,
            "sku": sku,
            "category_id": cat_id,
            "supplier_id": sup_id,
            "cost_price": cost_price,
            "selling_price": selling_price,
            "product_description": f"{pname} in {cat_name} category, supplied by verified Indian vendor.",
            "product_status": status,
            "created_at": created_at,
            "is_never_sold": pid in never_sold_pids,
            "is_loss_maker": pid in loss_maker_pids,
        })
    return products


def build_daily_weights():
    """Create 3-year daily order volume weights with YoY growth, festival spikes, and weekend surges."""
    days = []
    weights = []
    cur = START_DATE
    while cur <= END_DATE:
        w = 1.0
        # YoY organic growth
        if cur.year == 2023:
            w *= 0.82
        elif cur.year == 2024:
            w *= 1.00
        else:
            w *= 1.22

        # Festival & seasonal spikes (India: Jan Republic Day, Aug Freedom Sale, Oct-Nov Diwali/Dussehra, Dec Year-End)
        if cur.month in (10, 11):
            w *= 1.65
        elif cur.month == 8:
            w *= 1.25
        elif cur.month == 12:
            w *= 1.30
        elif cur.month == 1:
            w *= 1.15
        elif cur.month in (2, 6):
            w *= 0.85

        # Weekend shopping lift (Saturday=5, Sunday=6)
        if cur.weekday() in (5, 6):
            w *= 1.38

        days.append(cur)
        weights.append(w)
        cur += timedelta(days=1)
    return days, weights


def simulate_ecommerce(customers, categories, products):
    """
    Simulate 10,000 orders chronologically with exact inventory tracking,
    payments, returns, and inventory transactions so every ledger reconciles.
    """
    # Customer segments: ~55 never ordered, ~140 single-order, ~120 VIP high-freq, ~685 regular
    all_cids = [c["customer_id"] for c in customers]
    random.shuffle(all_cids)
    no_order_cids = set(all_cids[:55])
    single_order_cids = set(all_cids[55:195])
    vip_cids = set(all_cids[195:315])
    regular_cids = [c for c in all_cids[315:]]

    # Track inactive customers (~90 customers who won't order after 2025-05-01)
    inactive_cids = set(regular_cids[:90])

    # Pre-assign customer_ids for 10,000 orders
    order_customer_pool = []
    for cid in single_order_cids:
        order_customer_pool.append(cid)  # exactly 1 order

    # Fill remaining orders up to 10,000 from VIP and regular customers
    weighted_repeat = []
    for cid in vip_cids:
        weighted_repeat.extend([cid] * 6)
    for cid in regular_cids:
        weighted_repeat.extend([cid] * 2)

    while len(order_customer_pool) < 10000:
        order_customer_pool.append(random.choice(weighted_repeat))
    random.shuffle(order_customer_pool)

    # Generate 10,000 order dates and sort chronologically
    days, day_weights = build_daily_weights()
    cust_map = {c["customer_id"]: c for c in customers}

    order_specs = []
    for idx in range(10000):
        cid = order_customer_pool[idx]
        reg = cust_map[cid]["registration_date"]
        min_od = max(START_DATE, reg + timedelta(days=1))
        max_od = date(2025, 4, 30) if cid in inactive_cids else END_DATE
        if min_od > max_od:
            min_od = max(START_DATE, reg)
            max_od = END_DATE

        # Pick date from weighted days within [min_od, max_od]
        valid_indices = [i for i, d in enumerate(days) if min_od <= d <= max_od]
        if not valid_indices:
            oday = min_od
        else:
            w_sub = [day_weights[i] for i in valid_indices]
            chosen_idx = random.choices(valid_indices, weights=w_sub, k=1)[0]
            oday = days[chosen_idx]

        odt = datetime.combine(oday, datetime.min.time()) + timedelta(
            hours=random.randint(7, 23), minutes=random.randint(0, 59), seconds=random.randint(0, 59)
        )
        order_specs.append((odt, cid))

    order_specs.sort(key=lambda x: x[0])

    # Product selection weights (create fast-moving, slow-moving, and never-sold products)
    sellable_products = [p for p in products if not p["is_never_sold"]]
    prod_weights = []
    for p in sellable_products:
        cat_name = categories[p["category_id"] - 1]["category_name"]
        demand_mult = CATEGORY_PROFILES[cat_name][5]
        # Skew product popularity (Zipf-like) for fast-moving vs slow-moving
        r = random.random()
        if r < 0.12:
            tier = 3.2   # fast-moving
        elif r < 0.30:
            tier = 0.25  # slow-moving
        else:
            tier = 1.0
        prod_weights.append(demand_mult * tier)

    # Pair affinity groups for realistic market-basket co-purchases (Query 67)
    # Build product lookup by category for frequent co-occurrence (e.g., Electronics + Mobile Accessories)
    cat_to_prods = {}
    for p in sellable_products:
        cat_to_prods.setdefault(p["category_id"], []).append(p)

    # Initialize Inventory & Inventory_Transactions
    # Designate ~25 products to end out-of-stock and ~45 products to end low-stock
    out_of_stock_target = set(p["product_id"] for p in random.sample(sellable_products, 25))
    remaining_for_low = [p for p in sellable_products if p["product_id"] not in out_of_stock_target]
    low_stock_target = set(p["product_id"] for p in random.sample(remaining_for_low, 45))

    inventory = {}
    inv_transactions = []
    tx_id = 1

    for p in products:
        pid = p["product_id"]
        reorder_lvl = random.choice([10, 15, 20, 25, 30])
        if pid in out_of_stock_target:
            init_qty = random.randint(25, 65)
        elif pid in low_stock_target:
            init_qty = random.randint(35, 80)
        else:
            init_qty = random.randint(120, 320)

        inventory[pid] = {
            "inventory_id": pid,
            "product_id": pid,
            "quantity_available": init_qty,
            "reorder_level": reorder_lvl,
            "last_restock_date": date(2022, 12, 20),
            "last_updated": datetime(2022, 12, 20, 10, 0, 0),
        }
        inv_transactions.append({
            "transaction_id": tx_id,
            "product_id": pid,
            "transaction_type": "INITIAL_STOCK",
            "quantity_change": init_qty,
            "reference_id": None,
            "transaction_date": datetime(2022, 12, 20, 10, 0, 0),
            "description": f"Opening inventory balance for {p['sku']}",
        })
        tx_id += 1

    orders = []
    order_items = []
    payments = []
    product_returns = []

    oi_id = 1
    pay_id = 1
    ret_id = 1

    for oid, (odt, cid) in enumerate(order_specs, start=1):
        cust = cust_map[cid]
        # Order status probabilities
        # Recent orders (Dec 2025) can be Pending/Confirmed/Shipped; older orders mostly Delivered/Cancelled/Returned
        if odt.date() >= date(2025, 12, 20):
            ostatus = random.choices(
                ["Pending", "Confirmed", "Shipped", "Delivered", "Cancelled"],
                weights=[0.22, 0.22, 0.26, 0.22, 0.08],
                k=1,
            )[0]
        else:
            ostatus = random.choices(
                ["Delivered", "Cancelled", "Returned", "Shipped", "Confirmed", "Pending"],
                weights=[0.77, 0.09, 0.075, 0.025, 0.02, 0.02],
                k=1,
            )[0]

        # Choose 1 to 5 items (avg ~2.9 -> ~29,000 order_items)
        num_items = random.choices([1, 2, 3, 4, 5], weights=[0.18, 0.25, 0.28, 0.18, 0.11], k=1)[0]
        chosen_prods = []
        chosen_pids = set()
        attempts = 0
        while len(chosen_prods) < num_items and attempts < 25:
            attempts += 1
            p = random.choices(sellable_products, weights=prod_weights, k=1)[0]
            if p["product_id"] in chosen_pids:
                continue
            # Check inventory availability; if out-of-stock target ran low, restock non-target items
            qty_avail = inventory[p["product_id"]]["quantity_available"]
            if qty_avail < 3:
                if p["product_id"] not in out_of_stock_target and p["product_id"] not in low_stock_target:
                    restock_qty = random.randint(100, 220)
                    inventory[p["product_id"]]["quantity_available"] += restock_qty
                    inventory[p["product_id"]]["last_restock_date"] = odt.date()
                    inventory[p["product_id"]]["last_updated"] = odt
                    inv_transactions.append({
                        "transaction_id": tx_id,
                        "product_id": p["product_id"],
                        "transaction_type": "MANUAL_RESTOCK",
                        "quantity_change": restock_qty,
                        "reference_id": None,
                        "transaction_date": odt - timedelta(minutes=5),
                        "description": f"Automated replenishment for {p['sku']}",
                    })
                    tx_id += 1
                    qty_avail = inventory[p["product_id"]]["quantity_available"]
                else:
                    continue
            chosen_pids.add(p["product_id"])
            chosen_prods.append(p)

        if not chosen_prods:
            # Fallback to any well-stocked sellable product
            for p in sellable_products:
                if p["product_id"] not in out_of_stock_target and p["product_id"] not in low_stock_target:
                    if inventory[p["product_id"]]["quantity_available"] < 5:
                        restock_qty = 150
                        inventory[p["product_id"]]["quantity_available"] += restock_qty
                        inventory[p["product_id"]]["last_restock_date"] = odt.date()
                        inventory[p["product_id"]]["last_updated"] = odt
                        inv_transactions.append({
                            "transaction_id": tx_id,
                            "product_id": p["product_id"],
                            "transaction_type": "MANUAL_RESTOCK",
                            "quantity_change": restock_qty,
                            "reference_id": None,
                            "transaction_date": odt - timedelta(minutes=5),
                            "description": f"Fallback replenishment for {p['sku']}",
                        })
                        tx_id += 1
                    chosen_prods = [p]
                    break

        items_for_this_order = []
        items_subtotal_sum = Decimal("0.00")

        for p in chosen_prods:
            pid = p["product_id"]
            avail = inventory[pid]["quantity_available"]
            max_q = min(4, avail)
            if p["product_id"] in out_of_stock_target or p["product_id"] in low_stock_target:
                qty = 1 if avail >= 1 else 0
            else:
                qty = random.choices([1, 2, 3, 4], weights=[0.55, 0.27, 0.12, 0.06], k=1)[0]
                qty = min(qty, max_q)
            if qty <= 0:
                continue

            unit_price = p["selling_price"]
            unit_cost = p["cost_price"]
            gross_line = d2(unit_price * qty)

            # Line discount
            if p["is_loss_maker"]:
                disc_pct = random.uniform(0.05, 0.25)
            elif random.random() < 0.45:
                disc_pct = random.uniform(0.05, 0.22)
            else:
                disc_pct = 0.0

            item_disc = d2(float(gross_line) * disc_pct)
            if item_disc > gross_line:
                item_disc = gross_line
            subtotal = d2(gross_line - item_disc)
            items_subtotal_sum += subtotal

            # Deduct inventory on placement
            inventory[pid]["quantity_available"] -= qty
            inventory[pid]["last_updated"] = odt
            inv_transactions.append({
                "transaction_id": tx_id,
                "product_id": pid,
                "transaction_type": "PURCHASE_DEDUCTION",
                "quantity_change": -qty,
                "reference_id": oid,
                "transaction_date": odt,
                "description": f"Stock deducted for Order #{oid}",
            })
            tx_id += 1

            oi_rec = {
                "order_item_id": oi_id,
                "order_id": oid,
                "product_id": pid,
                "quantity": qty,
                "unit_price": unit_price,
                "unit_cost": unit_cost,
                "discount_amount": item_disc,
                "subtotal": subtotal,
            }
            items_for_this_order.append(oi_rec)
            order_items.append(oi_rec)
            oi_id += 1

        # Delivery date
        if ostatus in ("Delivered", "Returned"):
            deliv_date = odt.date() + timedelta(days=random.randint(2, 7))
        else:
            deliv_date = None

        shipping_cost = Decimal("0.00") if items_subtotal_sum >= Decimal("999.00") else Decimal(random.choice(["49.00", "79.00", "99.00"]))

        # Order-level cart coupon (strictly separate from Order_Items.discount_amount)
        if items_subtotal_sum >= Decimal("1500.00") and random.random() < 0.15:
            order_disc = Decimal(random.choice(["50.00", "100.00", "150.00", "200.00"]))
            if order_disc >= items_subtotal_sum:
                order_disc = Decimal("0.00")
        else:
            order_disc = Decimal("0.00")

        total_amount = d2(items_subtotal_sum + shipping_cost - order_disc)
        ship_city = cust["city"] if random.random() < 0.88 else pick_city()[0]
        ship_addr = f"{random.randint(10, 899)}, {fake.street_name()}, {ship_city}"

        orders.append({
            "order_id": oid,
            "customer_id": cid,
            "order_date": odt,
            "order_status": ostatus,
            "shipping_address": ship_addr[:250],
            "shipping_city": ship_city,
            "shipping_cost": shipping_cost,
            "discount_amount": order_disc,
            "total_amount": total_amount,
            "delivery_date": deliv_date,
        })

        # Handle Cancelled orders: restore inventory immediately
        if ostatus == "Cancelled":
            cancel_dt = odt + timedelta(hours=random.randint(1, 24))
            for oi_rec in items_for_this_order:
                pid = oi_rec["product_id"]
                q = oi_rec["quantity"]
                inventory[pid]["quantity_available"] += q
                inventory[pid]["last_updated"] = cancel_dt
                inv_transactions.append({
                    "transaction_id": tx_id,
                    "product_id": pid,
                    "transaction_type": "ORDER_CANCELLATION",
                    "quantity_change": q,
                    "reference_id": oid,
                    "transaction_date": cancel_dt,
                    "description": f"Stock restored on cancellation of Order #{oid}",
                })
                tx_id += 1

        # Handle Returns for 'Returned' orders (yields ~750-900 return items)
        has_refunded_return = False
        is_full_return = False
        if ostatus == "Returned" and items_for_this_order:
            # Return 1 or more items from the order (approx 1.15 return rows per returned order)
            num_ret_items = 1 if len(items_for_this_order) == 1 or random.random() < 0.82 else 2
            ret_items = random.sample(items_for_this_order, min(num_ret_items, len(items_for_this_order)))
            all_qty_returned = (len(ret_items) == len(items_for_this_order))

            for oi_rec in ret_items:
                qty_ordered = oi_rec["quantity"]
                # Partial vs Full item return
                if qty_ordered > 1 and random.random() < 0.45:
                    qty_ret = random.randint(1, qty_ordered - 1)
                    all_qty_returned = False
                else:
                    qty_ret = qty_ordered

                ret_status = random.choices(
                    ["Refunded", "Approved", "Requested", "Rejected"],
                    weights=[0.74, 0.12, 0.08, 0.06],
                    k=1,
                )[0]
                if ret_status in ("Refunded", "Approved"):
                    has_refunded_return = True

                # Proportionate net refund (never exceeds line subtotal)
                refund_amt = d2((oi_rec["subtotal"] / Decimal(qty_ordered)) * Decimal(qty_ret))
                if ret_status == "Rejected":
                    refund_amt = Decimal("0.00")

                ret_dt = datetime.combine(deliv_date + timedelta(days=random.randint(1, 14)), datetime.min.time()) + timedelta(
                    hours=random.randint(9, 20), minutes=random.randint(0, 59)
                )
                reason = weighted_choice(RETURN_REASONS)
                product_returns.append({
                    "return_id": ret_id,
                    "order_item_id": oi_rec["order_item_id"],
                    "return_date": ret_dt,
                    "return_reason": reason,
                    "quantity_returned": qty_ret,
                    "refund_amount": refund_amt,
                    "return_status": ret_status,
                })

                # Restore sellable inventory for Approved/Refunded returns
                if ret_status in ("Approved", "Refunded"):
                    pid = oi_rec["product_id"]
                    inventory[pid]["quantity_available"] += qty_ret
                    inventory[pid]["last_updated"] = ret_dt
                    inv_transactions.append({
                        "transaction_id": tx_id,
                        "product_id": pid,
                        "transaction_type": "RETURN_RESTOCK",
                        "quantity_change": qty_ret,
                        "reference_id": ret_id,
                        "transaction_date": ret_dt,
                        "description": f"Stock restored from Return #{ret_id} (Order #{oid})",
                    })
                    tx_id += 1

                ret_id += 1

            is_full_return = all_qty_returned and has_refunded_return

        # Payments generation (including realistic 1:N failed retry attempts)
        pmethod = weighted_choice(PAYMENT_METHODS)
        if ostatus == "Cancelled":
            pstatus = random.choices(["Failed", "Refunded"], weights=[0.55, 0.45], k=1)[0]
            payments.append({
                "payment_id": pay_id,
                "order_id": oid,
                "payment_date": odt + timedelta(minutes=2),
                "payment_method": pmethod,
                "payment_status": pstatus,
                "payment_amount": total_amount,
                "transaction_reference": f"TXN-{odt.strftime('%Y%m%d')}-{pay_id:06d}",
            })
            pay_id += 1
        elif ostatus == "Pending":
            if random.random() < 0.25:
                payments.append({
                    "payment_id": pay_id,
                    "order_id": oid,
                    "payment_date": odt + timedelta(minutes=1),
                    "payment_method": pmethod,
                    "payment_status": "Failed",
                    "payment_amount": total_amount,
                    "transaction_reference": f"TXN-{odt.strftime('%Y%m%d')}-{pay_id:06d}",
                })
                pay_id += 1
            payments.append({
                "payment_id": pay_id,
                "order_id": oid,
                "payment_date": odt + timedelta(minutes=3),
                "payment_method": "Cash on Delivery" if random.random() < 0.5 else pmethod,
                "payment_status": "Pending",
                "payment_amount": total_amount,
                "transaction_reference": f"TXN-{odt.strftime('%Y%m%d')}-{pay_id:06d}",
            })
            pay_id += 1
        else:
            # Confirmed, Shipped, Delivered, Returned
            # ~5% chance of an initial failed attempt followed by successful payment (demonstrates 1:N join trap!)
            if random.random() < 0.05:
                payments.append({
                    "payment_id": pay_id,
                    "order_id": oid,
                    "payment_date": odt + timedelta(minutes=1),
                    "payment_method": pmethod,
                    "payment_status": "Failed",
                    "payment_amount": total_amount,
                    "transaction_reference": f"TXN-{odt.strftime('%Y%m%d')}-{pay_id:06d}",
                })
                pay_id += 1

            if ostatus == "Returned" and has_refunded_return:
                final_pstatus = "Refunded" if is_full_return else "Partially Refunded"
            else:
                final_pstatus = "Paid"

            payments.append({
                "payment_id": pay_id,
                "order_id": oid,
                "payment_date": odt + timedelta(minutes=4),
                "payment_method": pmethod,
                "payment_status": final_pstatus,
                "payment_amount": total_amount,
                "transaction_reference": f"TXN-{odt.strftime('%Y%m%d')}-{pay_id:06d}",
            })
            pay_id += 1

    # Final adjustment pass so out_of_stock_target actually ends at 0 and low_stock_target ends in [1, reorder_level]
    for p in sellable_products:
        pid = p["product_id"]
        inv = inventory[pid]
        if pid in out_of_stock_target and inv["quantity_available"] > 0:
            diff = inv["quantity_available"]
            inv["quantity_available"] = 0
            inv["last_updated"] = datetime(2025, 12, 30, 18, 0, 0)
            inv_transactions.append({
                "transaction_id": tx_id,
                "product_id": pid,
                "transaction_type": "ADJUSTMENT",
                "quantity_change": -diff,
                "reference_id": None,
                "transaction_date": datetime(2025, 12, 30, 18, 0, 0),
                "description": f"Year-end stock audit adjustment (stockout) for {p['sku']}",
            })
            tx_id += 1
        elif pid in low_stock_target:
            target = random.randint(2, inv["reorder_level"])
            if inv["quantity_available"] > inv["reorder_level"] or inv["quantity_available"] == 0:
                diff = target - inv["quantity_available"]
                if diff != 0:
                    inv["quantity_available"] = target
                    inv["last_updated"] = datetime(2025, 12, 30, 18, 0, 0)
                    inv_transactions.append({
                        "transaction_id": tx_id,
                        "product_id": pid,
                        "transaction_type": "ADJUSTMENT",
                        "quantity_change": diff,
                        "reference_id": None,
                        "transaction_date": datetime(2025, 12, 30, 18, 0, 0),
                        "description": f"Year-end cycle count adjustment for {p['sku']}",
                    })
                    tx_id += 1

    # Verify inventory reconciliation invariant
    tx_sums = {}
    for tx in inv_transactions:
        tx_sums[tx["product_id"]] = tx_sums.get(tx["product_id"], 0) + tx["quantity_change"]
    for pid, inv in inventory.items():
        assert tx_sums.get(pid, 0) == inv["quantity_available"], f"Mismatch on product {pid}"

    inv_list = [inventory[p["product_id"]] for p in products]
    return orders, order_items, payments, inv_list, product_returns, inv_transactions


def write_csv(filename, rows, fieldnames):
    path = DATASETS_DIR / filename
    with open(path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        for r in rows:
            writer.writerow({k: r[k] for k in fieldnames})


def write_batched_inserts(f, table, cols, rows, batch_size=500):
    col_list = ", ".join(cols)
    for i in range(0, len(rows), batch_size):
        chunk = rows[i : i + batch_size]
        f.write(f"INSERT INTO {table} ({col_list}) VALUES\n")
        value_lines = []
        for r in chunk:
            vals = ", ".join(sql_escape(r[c]) for c in cols)
            value_lines.append(f"    ({vals})")
        f.write(",\n".join(value_lines))
        f.write(";\n\n")


def generate_sql_seed(customers, categories, suppliers, products, orders, order_items, payments, inventory, returns, inv_tx):
    with open(SQL_SEED_PATH, "w", encoding="utf-8") as f:
        f.write("-- ============================================================================\n")
        f.write("-- RetailIQ – Sales, Inventory and Customer Analytics System\n")
        f.write("-- Script: 05_insert_data.sql\n")
        f.write("-- Purpose: Seed realistic 3-year Indian e-commerce dataset (2023-2025).\n")
        f.write("-- Safety: Disables inventory triggers during bulk load to prevent double-counting.\n")
        f.write("-- ============================================================================\n\n")
        f.write("USE retailiq_db;\n\n")
        f.write("SET @OLD_AUTOCOMMIT = @@AUTOCOMMIT;\n")
        f.write("SET AUTOCOMMIT = 0;\n")
        f.write("SET @DISABLE_RETAILIQ_TRIGGERS = 1;\n\n")

        write_batched_inserts(
            f, "Categories",
            ["category_id", "category_name", "description"],
            categories,
        )
        write_batched_inserts(
            f, "Suppliers",
            ["supplier_id", "supplier_name", "contact_person", "email", "phone", "city", "state", "country"],
            suppliers,
        )
        write_batched_inserts(
            f, "Customers",
            ["customer_id", "first_name", "last_name", "email", "phone", "gender", "date_of_birth", "city", "state", "country", "registration_date", "created_at"],
            customers,
        )
        write_batched_inserts(
            f, "Products",
            ["product_id", "product_name", "sku", "category_id", "supplier_id", "cost_price", "selling_price", "product_description", "product_status", "created_at"],
            products,
        )
        write_batched_inserts(
            f, "Inventory",
            ["inventory_id", "product_id", "quantity_available", "reorder_level", "last_restock_date", "last_updated"],
            inventory,
        )
        write_batched_inserts(
            f, "Orders",
            ["order_id", "customer_id", "order_date", "order_status", "shipping_address", "shipping_city", "shipping_cost", "discount_amount", "total_amount", "delivery_date"],
            orders,
        )
        write_batched_inserts(
            f, "Order_Items",
            ["order_item_id", "order_id", "product_id", "quantity", "unit_price", "unit_cost", "discount_amount", "subtotal"],
            order_items,
        )
        write_batched_inserts(
            f, "Payments",
            ["payment_id", "order_id", "payment_date", "payment_method", "payment_status", "payment_amount", "transaction_reference"],
            payments,
        )
        write_batched_inserts(
            f, "Product_Returns",
            ["return_id", "order_item_id", "return_date", "return_reason", "quantity_returned", "refund_amount", "return_status"],
            returns,
        )
        write_batched_inserts(
            f, "Inventory_Transactions",
            ["transaction_id", "product_id", "transaction_type", "quantity_change", "reference_id", "transaction_date", "description"],
            inv_tx,
        )

        f.write("COMMIT;\n")
        f.write("SET @DISABLE_RETAILIQ_TRIGGERS = 0;\n")
        f.write("SET AUTOCOMMIT = @OLD_AUTOCOMMIT;\n")


def main():
    DATASETS_DIR.mkdir(parents=True, exist_ok=True)

    customers = generate_customers(1000)
    categories = generate_categories()
    suppliers = generate_suppliers(50)
    products = generate_products(categories, suppliers, 500)
    orders, order_items, payments, inventory, returns, inv_tx = simulate_ecommerce(customers, categories, products)

    write_csv("customers.csv", customers, ["customer_id", "first_name", "last_name", "email", "phone", "gender", "date_of_birth", "city", "state", "country", "registration_date", "created_at"])
    write_csv("categories.csv", categories, ["category_id", "category_name", "description"])
    write_csv("suppliers.csv", suppliers, ["supplier_id", "supplier_name", "contact_person", "email", "phone", "city", "state", "country"])
    write_csv("products.csv", products, ["product_id", "product_name", "sku", "category_id", "supplier_id", "cost_price", "selling_price", "product_description", "product_status", "created_at"])
    write_csv("inventory.csv", inventory, ["inventory_id", "product_id", "quantity_available", "reorder_level", "last_restock_date", "last_updated"])
    write_csv("orders.csv", orders, ["order_id", "customer_id", "order_date", "order_status", "shipping_address", "shipping_city", "shipping_cost", "discount_amount", "total_amount", "delivery_date"])
    write_csv("order_items.csv", order_items, ["order_item_id", "order_id", "product_id", "quantity", "unit_price", "unit_cost", "discount_amount", "subtotal"])
    write_csv("payments.csv", payments, ["payment_id", "order_id", "payment_date", "payment_method", "payment_status", "payment_amount", "transaction_reference"])
    write_csv("product_returns.csv", returns, ["return_id", "order_item_id", "return_date", "return_reason", "quantity_returned", "refund_amount", "return_status"])
    write_csv("inventory_transactions.csv", inv_tx, ["transaction_id", "product_id", "transaction_type", "quantity_change", "reference_id", "transaction_date", "description"])

    generate_sql_seed(customers, categories, suppliers, products, orders, order_items, payments, inventory, returns, inv_tx)

    print("Dataset generation complete:")
    print(f"  Customers:              {len(customers)}")
    print(f"  Categories:             {len(categories)}")
    print(f"  Suppliers:              {len(suppliers)}")
    print(f"  Products:               {len(products)}")
    print(f"  Inventory:              {len(inventory)}")
    print(f"  Orders:                 {len(orders)}")
    print(f"  Order_Items:            {len(order_items)}")
    print(f"  Payments:               {len(payments)}")
    print(f"  Product_Returns:        {len(returns)}")
    print(f"  Inventory_Transactions: {len(inv_tx)}")
    print(f"  SQL Seed Size (MB):     {SQL_SEED_PATH.stat().st_size / (1024*1024):.2f}")


if __name__ == "__main__":
    main()
