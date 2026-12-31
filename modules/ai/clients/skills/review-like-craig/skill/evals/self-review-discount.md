# Self-review: extract duplicate discount rule

I extracted the identical rule from `Total` and `InvoiceTotal`. All amounts are cents. The existing rule discounts subtotals strictly above 10000 by 10%. Tax is 6% of the discounted total. The unchanged subtotal and tax helpers are pure. Existing boundary tests for both public paths cover 9999, 10000 and 10001; two representative examples follow.

```go
type Order struct {
    Items []LineItem
}

type LineItem struct {
    Price    Money
    Quantity int
}

func (o *Order) Total() Money {
    return o.subtotal().Minus(o.loyaltyDiscount())
}

func (o *Order) InvoiceTotal() Money {
    return o.subtotal().Minus(o.loyaltyDiscount()).Plus(o.tax())
}

func (o *Order) loyaltyDiscount() Money {
    if o.subtotal().GreaterThan(Threshold) {
        return o.subtotal().Times(DiscountRate)
    }
    return Zero
}
```

Tests:

```go
func TestOrderTotal(t *testing.T) {
    order := Order{Items: []LineItem{{Price: 20000, Quantity: 1}}}
    if got, want := order.Total(), Money(18000); got != want {
        t.Fatalf("Total = %v, want %v", got, want)
    }
}

func TestOrderInvoiceTotal(t *testing.T) {
    order := Order{Items: []LineItem{{Price: 20000, Quantity: 1}}}
    if got, want := order.InvoiceTotal(), Money(19080); got != want {
        t.Fatalf("InvoiceTotal = %v, want %v", got, want)
    }
}
```
