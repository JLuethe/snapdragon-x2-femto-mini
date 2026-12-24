    // Only allow the Q2_0 routed experts and Q3_K projections.
    if (!ggml_op_is_empty(op->op) && !ggml_is_empty(op)) {
        const auto * w = op->src[0];
        const bool expert = w && op->op == GGML_OP_MUL_MAT_ID &&
                            w->type == GGML_TYPE_Q2_0 && w->ne[2] == 128;
        const bool projection = w && op->op == GGML_OP_MUL_MAT && w->type == GGML_TYPE_Q3_K;
        if (!expert && !projection) return false;
    }
