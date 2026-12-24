    // Only allow the Q2_0 routed experts and the original output projection.
    if (!ggml_op_is_empty(op->op) && !ggml_is_empty(op)) {
        const auto * w = op->src[0];
        const bool expert = w && op->op == GGML_OP_MUL_MAT_ID &&
                            w->type == GGML_TYPE_Q2_0 && w->ne[2] == 128;
        const bool head = w && op->op == GGML_OP_MUL_MAT && w->type == GGML_TYPE_Q3_K &&
                          w->ne[0] == 2304 && w->ne[1] == 201024;
        if (!expert && !head) return false;
    }
