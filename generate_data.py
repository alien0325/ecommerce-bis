import sqlite3
import pandas as pd
import numpy as np
from datetime import datetime, timedelta
import random

np.random.seed(42)
random.seed(42)

print("Generating E-Commerce Database...")

# Create database
conn = sqlite3.connect('data/ecommerce.db')
cursor = conn.cursor()

# Execute schema
with open('sql/schema.sql', 'r') as f:
    cursor.executescript(f.read())

# Generate Customers (2000)
print("Creating customers...")
customers = []
cities = ['Mumbai', 'Delhi', 'Bangalore', 'Hyderabad', 'Chennai', 'Kolkata', 'Pune', 'Jaipur']
for i in range(1, 2001):
    signup_date = datetime(2023, 1, 1) + timedelta(days=random.randint(0, 730))
    customers.append((
        i,
        f'Customer_{i}',
        f'customer{i}@email.com',
        random.choice(cities),
        signup_date.strftime('%Y-%m-%d')
    ))

cursor.executemany('INSERT INTO customers VALUES (?,?,?,?,?)', customers)

# Generate Products (100)
print("Creating products...")
categories = ['Electronics', 'Clothing', 'Home & Kitchen', 'Books', 'Sports', 'Toys']
products = []
for i in range(1, 101):
    category = random.choice(categories)
    cost = random.uniform(10, 500)
    selling = cost * random.uniform(1.2, 2.5)
    products.append((
        i,
        f'Product_{i}',
        category,
        round(cost, 2),
        round(selling, 2)
    ))

cursor.executemany('INSERT INTO products VALUES (?,?,?,?,?)', products)

# Generate Orders (10000)
print("Creating orders...")
orders = []
order_items = []
payments = []
order_id = 1
order_item_id = 1

for customer_id in range(1, 2001):
    # Each customer makes 1-10 orders
    num_orders = random.choices([1,2,3,4,5,6,7,8,9,10], weights=[20,15,12,10,8,6,5,4,3,2])[0]
    
    customer_signup = datetime.strptime(customers[customer_id-1][4], '%Y-%m-%d')
    
    for _ in range(num_orders):
        order_date = customer_signup + timedelta(days=random.randint(0, 365))
        payment_method = random.choice(['Credit Card', 'Debit Card', 'UPI', 'Cash on Delivery'])
        
        # Order items
        num_items = random.randint(1, 5)
        total_amount = 0
        
        for _ in range(num_items):
            product = random.choice(products)
            quantity = random.randint(1, 3)
            price = product[4]  # selling_price
            
            order_items.append((
                order_item_id,
                order_id,
                product[0],  # product_id
                quantity,
                price
            ))
            
            total_amount += price * quantity
            order_item_id += 1
        
        orders.append((
            order_id,
            customer_id,
            order_date.strftime('%Y-%m-%d'),
            round(total_amount, 2),
            payment_method
        ))
        
        # Payment
        payment_status = random.choices(['Completed', 'Pending', 'Failed'], weights=[90, 7, 3])[0]
        payments.append((
            order_id,
            order_id,
            payment_status,
            order_date.strftime('%Y-%m-%d')
        ))
        
        order_id += 1

cursor.executemany('INSERT INTO orders VALUES (?,?,?,?,?)', orders)
cursor.executemany('INSERT INTO order_items VALUES (?,?,?,?,?)', order_items)
cursor.executemany('INSERT INTO payments VALUES (?,?,?,?)', payments)

conn.commit()
conn.close()

print(f"\n✅ Database created successfully!")
print(f"   - Customers: 2,000")
print(f"   - Products: 100")
print(f"   - Orders: {len(orders)}")
print(f"   - Order Items: {len(order_items)}")
print(f"   - Payments: {len(payments)}")
print(f"\n💾 Database saved to: data/ecommerce.db")
