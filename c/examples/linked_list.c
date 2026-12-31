/*
 * linked_list.c - Singly linked list using C99 typedefs, compound literals,
 * and designated initializers.
 */

typedef unsigned long size_t;

typedef struct Node Node;
struct Node {
    int value;
    Node *next;
};

typedef struct {
    Node *head;
    size_t length;
} List;

static inline List list_empty(void) {
    return (List){ .head = (Node *)0, .length = 0UL };
}

static void list_push(List *list, Node *node) {
    node->next = list->head;
    list->head = node;
    list->length++;
}

int sum_list(const List *list) {
    int total = 0;
    for (const Node *cur = list->head; cur != (const Node *)0; cur = cur->next) {
        total += cur->value;
    }
    return total;
}

int demo_list(void) {
    List xs = list_empty();
    Node a = { .value = 10, .next = (Node *)0 };
    Node b = { .value = 20, .next = (Node *)0 };
    list_push(&xs, &a);
    list_push(&xs, &b);
    return sum_list(&xs);
}
