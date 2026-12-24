    // Limit offload to the 26B vocabulary projection. Keep graph metadata
    // eligible so the scheduler can place the HTP weight before allocation.
    if (!ggml_op_is_empty(op->op) && !ggml_is_empty(op)) {
        const auto * w = op->src[0];
        if (op->op != GGML_OP_MUL_MAT || !w || w->ne[0] != 2304 ||
            w->ne[1] != 201024 || (w->type != GGML_TYPE_Q8_0 && w->type != GGML_TYPE_Q3_K)) {
            return false;
        }
    }
